# Evidencias de infraestructura (Jeremy Vilaña)

Infraestructura en Azure for Students para los 3 nodos de la base distribuida.

- Grupo de recursos: `rg-kfc-grupo2` | Región: Spain Central
- Red virtual: `vm-kfc-kiosco1-vnet` (10.0.0.0/16), subred 10.0.0.0/24
- NSG `nsg-kfc`: SSH-22 (300), SQL-1433 (310, solo IPs del grupo), APP-3000 (320)
- Ubuntu Server 22.04 LTS + SQL Server 2022 Developer

| VM | Kiosco | Tamaño | IP privada |
|---|---|---|---|
| vm-kfc-kiosco1 | Cumbayá | Standard_D2s_v4 | 10.0.0.4 |
| vm-kfc-kiosco2 | Sangolquí | Standard_D2s_v4 | 10.0.0.5 |
| vm-kfc-kiosco3 | Norte y Sur | Standard_D2_v4 | 10.0.0.6 |

## Capturas

| Archivo | Qué muestra |
|---|---|
| `evidencia_cupo/` | Créditos de Azure y cuota rechazada en West US (por eso se usó Spain Central) |
| `Infra_04_grupo_recursos.png` | Grupo de recursos con todos los recursos |
| `Infra_05_VMs_en_ejecucion.png` | Las 3 VMs en ejecución |
| `Infra_06_VM1/2/3.png` | Detalle de cada VM |
| `Infra_07a/b/c_*.png` | Reglas de puertos del NSG (IPs de casa del grupo difuminadas) |
| `Infra_08_SQL_instalado.png` | SQL Server instalado |
| `Infra_09_10_SQL_activo_y_1433_entre_VMs.png` | SQL Server activo y puerto 1433 entre VMs |
| `Infra_11_IPs_y_regla_1433.png` | IPs públicas/privadas y regla SQL-1433 |
| `Huellas_SSH_ED25519.png` | Huellas SSH de las VMs |
| `kiosco3_detenido_*.jpg` | Kiosco 3 detenido (prueba de nodo caído) |
| `datos_vms.txt` | Resumen de la infraestructura |

Las credenciales (kfcadmin, sa) no se suben al repositorio.
