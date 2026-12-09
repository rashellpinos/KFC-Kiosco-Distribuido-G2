# KFC-Kiosco-Distribuido-G2

Proyecto final de la asignatura **Gestión de Base de Datos (NRC 36563)** — Universidad de las Fuerzas Armadas **ESPE**.

Sistema distribuido de kioscos de autoservicio para **KFC** desplegado sobre tres máquinas virtuales en **Microsoft Azure**, donde cada sucursal opera de manera autónoma con su propia instancia de **SQL Server 2022**, su backend en **Node.js / Express** y su interfaz web, conectándose entre sí mediante **Linked Servers** para ejecutar consultas globales en tiempo real.

---

## Integrantes y Roles (Grupo 2)

| Integrante | Rama GitHub | Responsabilidad Principal |
| :--- | :--- | :--- |
| **Jeremy Vilaña** | `infraestructura` | Creación y configuración de las 3 VMs en Azure, red virtual, reglas de firewall (NSG) e instalación de SQL Server 2022. |
| **Amaro Caiza** | `base-y-app` | Despliegue del backend y frontend en Node.js con PM2 en los 3 nodos y carga de scripts SQL base. |
| **Estefano Ramírez** | `distribuido` | Configuración de los 6 Linked Servers, ejecución de las 10 consultas distribuidas, evidencias e informe final. |
| **Rashell Pinos** | `main` | Creación y administración del repositorio, integración de ramas (Pull Requests), pruebas funcionales, prueba de tolerancia a fallos y documentación. |

**Docente:** Ing. David Ismael Sosa Zuñiga

---

## Arquitectura del Sistema

Los tres nodos se alojan en la región **Spain Central** de Microsoft Azure dentro del grupo de recursos `rg-kfc-grupo2` y comparten la misma red virtual (`vm-kfc-kiosco1-vnet`, subred `10.0.0.0/24`).

| Nodo | Sucursal | Máquina Virtual | IP Pública | IP Privada | Base de Datos | `KIOSCO_ID` |
| :--- | :--- | :--- | :--- | :--- | :--- | :---: |
| **Nodo 1** | Cumbayá | `vm-kfc-kiosco1` | `68.221.184.89` | `10.0.0.4` | `KFC_Kiosco1` | `1` |
| **Nodo 2** | Sangolquí | `vm-kfc-kiosco2` | `158.158.38.125` | `10.0.0.5` | `KFC_Kiosco2` | `3` |
| **Nodo 3** | Norte y Sur | `vm-kfc-kiosco3` | `158.158.53.227` | `10.0.0.6` | `KFC_Kiosco3` | `5` |

### Especificaciones Técnicas y Seguridad
* **Cómputo:** 3 VMs Ubuntu Server 22.04 LTS (`Standard D2s_v4` — 2 vCPU, 8 GiB RAM).
* **Base de Datos:** Microsoft SQL Server 2022 Developer Edition con comunicación interna por IP privada (puerto `1433`).
* **Firewall (`nsg-kfc`):**
  * **Puerto `22` (TCP):** Administración remota vía SSH.
  * **Puerto `1433` (TCP):** Acceso a SQL Server restringido únicamente a las direcciones IP públicas de los integrantes del grupo.
  * **Puerto `3000` (TCP):** Acceso público a la aplicación web de cada kiosco.

---

## Modelo de Datos y Estrategia de Distribución

El esquema consta de **12 tablas** relacionales sin ciclos (`COMBO_PRODUCTO` resuelve la relación N:M entre combos y productos) diseñadas bajo un esquema híbrido:

* **Fragmentación Horizontal (`WHERE sucursal = nodo`):** Cada kiosco almacena exclusivamente los registros operativos y ventas de su sucursal (`SUCURSAL`, `KIOSCO`, `CLIENTE`, `PEDIDO`, `DETALLE_PEDIDO`, `PAGO`, `CABECERA_FACTURA`).
* **Réplica Total (en los 3 nodos):** El catálogo de productos y medios de pago se encuentra replicado íntegramente en los tres servidores (`CATEGORIA`, `PRODUCTO`, `COMBO`, `COMBO_PRODUCTO`, `FORMA_PAGO`), permitiendo que cada kiosco continúe vendiendo de forma autónoma incluso si se pierde conectividad con los demás nodos.

---

## Linked Servers y Consultas Distribuidas

Cada nodo tiene registrados a los otros dos nodos mediante el proveedor `MSOLEDBSQL` (`sp_addlinkedserver`, `sp_addlinkedsrvlogin`, `sp_testlinkedserver`), totalizando **6 servidores vinculados** que permiten consultar objetos remotos mediante nomenclatura de cuatro partes (por ejemplo: `KIOSCO2.KFC_Kiosco2.dbo.PEDIDO`).

Se implementaron **10 consultas distribuidas** utilizando `UNION ALL` y cláusulas `COLLATE DATABASE_DEFAULT` para consolidar la información de toda la cadena:

1. **Pedidos por nodo** (30 pedidos de carga inicial: 13 + 6 + 11; 37 pedidos tras las compras de prueba: 16 + 9 + 12).
2. **Total facturado** de la cadena (`$634.73` acumulados tras las pruebas).
3. **Kioscos activos de la cadena**.
4. **Combos más vendidos** (liderado por *Combo Crispy* con 11 unidades).
5. **Adicionales más vendidos**.
6. **Recaudación por forma de pago**.
7. **Clientes con compras en múltiples nodos** (2 clientes detectados).
8. **Pedidos pendientes / no entregados**.
9. **Ticket promedio** por sucursal y global.
10. **Consistencia de la réplica** (verificación de 0 diferencias entre los menús de los 3 nodos).

---

## Aplicación Web del Kiosco

Desarrollada en **Node.js** con **Express** y el conector **mssql**, ejecutándose de forma persistente mediante **PM2** en el puerto `3000`:

* `GET /api/menu` — Obtiene combos, productos adicionales y formas de pago desde la base local.
* `POST /api/pedidos` — Registra pedido, detalle, pago y cabecera de factura dentro de una **transacción ACID** (con `ROLLBACK` automático ante cualquier fallo) e IVA del 15%.
* `GET /api/red` — Consulta el estado en línea de los 3 kioscos a través de los Linked Servers y demuestra tolerancia a fallos ante la caída de un nodo.

---

## Estructura del Repositorio

```text
KFC-Kiosco-Distribuido-G2/
├── public/                      # Interfaz web del kiosco (index.html, styles.css, app.js)
├── sql/
│   ├── 01_Nodo1_VM.sql          # Creación y carga de la base del Nodo 1 (Cumbayá)
│   ├── 02_Nodo2_VM.sql          # Creación y carga de la base del Nodo 2 (Sangolquí)
│   ├── 03_Nodo3_VM.sql          # Creación y carga de la base del Nodo 3 (Norte y Sur)
│   ├── linked-server/           # 04-06: Linked Servers de cada nodo hacia los otros dos
│   └── consultas/               # 07: las 10 consultas distribuidas; Consulta05-10 por separado
├── evidencias/
│   ├── jeremy/                  # Infraestructura en Azure: VMs, red, NSG y SQL Server
│   ├── amaro/                   # Despliegue de la app en los 3 kioscos
│   ├── estefano/                # Bases cargadas, Linked Servers, consultas y red de kioscos
│   └── rashell/                 # Repositorio, compras de prueba y nodo caído
├── docs/                        # Informe final (PDF) y presentación
├── server.js                    # Servidor Express y endpoints REST
├── db.js                        # Pool de conexión a SQL Server
├── package.json                 # Dependencias del proyecto Node.js
├── .env.example                 # Plantilla de variables de entorno (sin credenciales reales)
└── README.md                    # Documentación general del proyecto
```

---

## Evidencias

### Jeremy Vilaña — Infraestructura en Azure
- [Huellas SSH ED25519](evidencias/jeremy/Huellas_SSH_ED25519.png)
- [Infra 04 grupo recursos](evidencias/jeremy/Infra_04_grupo_recursos.png)
- [Infra 05 VMs en ejecucion](evidencias/jeremy/Infra_05_VMs_en_ejecucion.png)
- [Infra 06 VM1](evidencias/jeremy/Infra_06_VM1.png)
- [Infra 06 VM2](evidencias/jeremy/Infra_06_VM2.png)
- [Infra 06 VM3](evidencias/jeremy/Infra_06_VM3.png)
- [Infra 07a reglas puertos](evidencias/jeremy/Infra_07a_reglas_puertos.png)
- [Infra 07b origen reglas](evidencias/jeremy/Infra_07b_origen_reglas.png)
- [Infra 07c SQL-1433 origenes](evidencias/jeremy/Infra_07c_SQL-1433_origenes.png)
- [Infra 08 SQL instalado](evidencias/jeremy/Infra_08_SQL_instalado.png)
- [Infra 09 10 SQL activo y 1433 entre VMs](evidencias/jeremy/Infra_09_10_SQL_activo_y_1433_entre_VMs.png)
- [Infra 11 IPs y regla 1433](evidencias/jeremy/Infra_11_IPs_y_regla_1433.png)
- [kiosco3 detenido consola](evidencias/jeremy/kiosco3_detenido_consola.jpg)
- [kiosco3 detenido portal](evidencias/jeremy/kiosco3_detenido_portal.jpg)

### Amaro Caiza — Despliegue de la aplicación
- [Kiosco 1: aplicación en línea con PM2](evidencias/amaro/App_01_K1.png)
- [Kiosco 2: aplicación en línea con PM2](evidencias/amaro/App_01_K2.png)
- [Kiosco 3: aplicación en línea con PM2](evidencias/amaro/App_01_K3.png)
- [Kiosco 1: interfaz de autoservicio](evidencias/amaro/App_02_K1.png)
- [Kiosco 2: interfaz de autoservicio](evidencias/amaro/App_02_K2.png)
- [Kiosco 3: interfaz de autoservicio](evidencias/amaro/App_02_K3.png)

### Estefano Ramírez — Linked Servers y consultas distribuidas
- [Red de kioscos desde la app](evidencias/estefano/App_Red.png)
- [Base del Kiosco 1 cargada](evidencias/estefano/Base_K1.png)
- [Base del Kiosco 2 cargada](evidencias/estefano/Base_K2.png)
- [Base del Kiosco 3 cargada](evidencias/estefano/Base_K3.png)
- [Consulta 01](evidencias/estefano/Consulta01.png)
- [Consulta 01 tras las compras de prueba](evidencias/estefano/Consulta01_despues.png)
- [Consulta 02](evidencias/estefano/Consulta02.png)
- [Consulta 02 tras las compras de prueba](evidencias/estefano/Consulta02_despues.png)
- [Consulta 03](evidencias/estefano/Consulta03.png)
- [Consulta 04](evidencias/estefano/Consulta04.png)
- [Consulta 05](evidencias/estefano/Consulta05.png)
- [Consulta 06](evidencias/estefano/Consulta06.png)
- [Consulta 07](evidencias/estefano/Consulta07.png)
- [Consulta 08](evidencias/estefano/Consulta08.png)
- [Consulta 09](evidencias/estefano/Consulta09.png)
- [Consulta 10](evidencias/estefano/Consulta10.png)
- [Linked Server del Kiosco 1](evidencias/estefano/Linked_K1.png)
- [Script del Linked Server (Kiosco 1)](evidencias/estefano/Linked_K1_script.png)
- [Linked Server del Kiosco 2](evidencias/estefano/Linked_K2.png)
- [Linked Server del Kiosco 3](evidencias/estefano/Linked_K3.png)
- [Últimos pedidos en los 3 nodos](evidencias/estefano/Ultimos_pedidos.png)

### Rashell Pinos — Repositorio, compras de prueba y nodo caído
- [Colaboradores del repositorio](evidencias/rashell/Rashell_01.png)
- [Gráfico de ramas en GitHub](evidencias/rashell/Rashell_02.png)
- [Kiosco 1: compra de prueba (1)](evidencias/rashell/Rashell_K1_01.png)
- [Kiosco 1: compra de prueba (2)](evidencias/rashell/Rashell_K1_02.png)
- [Kiosco 1: compra de prueba (3)](evidencias/rashell/Rashell_K1_03.png)
- [Kiosco 1: compra de prueba (4)](evidencias/rashell/Rashell_K1_04.png)
- [Kiosco 2: compra de prueba (1)](evidencias/rashell/Rashell_K2_01.png)
- [Kiosco 2: compra de prueba (2)](evidencias/rashell/Rashell_K2_02.png)
- [Kiosco 2: compra de prueba (3)](evidencias/rashell/Rashell_K2_03.png)
- [Kiosco 2: compra de prueba (4)](evidencias/rashell/Rashell_K2_04.png)
- [Kiosco 3: compra de prueba (1)](evidencias/rashell/Rashell_K3_01.png)
- [Kiosco 3: compra de prueba (2)](evidencias/rashell/Rashell_K3_02.png)
- [Kiosco 3: compra de prueba (3)](evidencias/rashell/Rashell_K3_03.png)
- [Kiosco 3: compra de prueba (4)](evidencias/rashell/Rashell_K3_04.png)
- [Nodo caído 1: Kiosco 3 detenido en Azure](evidencias/rashell/Rashell_NodoCaido_Parte1.jpeg)
- [Nodo caído 2: KIOSCO3 sin conexión](evidencias/rashell/Rashell_NodoCaido_Parte2.png)
- [Nodo caído 3: red restablecida](evidencias/rashell/Rashell_NodoCaido_Parte3.png)
- [Red de kioscos](evidencias/rashell/Rashell_Red.png)

### Documentos finales
- [Informe final (PDF)](docs/Grupo2_KFC_Distribuido.pdf)
- [Presentación (PDF)](docs/Grupo2_KFC_Distribuido_Presentacion.pdf)
