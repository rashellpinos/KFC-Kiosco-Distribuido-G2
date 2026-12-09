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

1. **Pedidos por nodo** (30 pedidos de carga inicial: 13 + 6 + 11; 36 pedidos tras las compras de prueba: 15 + 9 + 12).
2. **Total facturado** de la cadena (`$626` acumulados tras las pruebas).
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
├── public/                  # Interfaz web del kiosco (index.html, styles.css, app.js)
├── sql/                     # Scripts de creación/carga por nodo, Linked Servers y 10 consultas
├── docs/                    # Evidencias técnicas, capturas, informe final y presentación
├── server.js                # Servidor Express y endpoints REST
├── db.js                    # Pool de conexión a SQL Server
├── package.json             # Dependencias del proyecto Node.js
├── .env.example             # Plantilla de variables de entorno (sin credenciales reales)
└── README.md                # Documentación general del proyecto
