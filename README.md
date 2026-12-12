# Proyecto 01 — BFN: ETL con Arquitectura Medallion en SQL Server

Curso ISW-623 Bases de Datos Avanzadas — UTN.

Proceso ETL en T-SQL que integra la información del Banco Financiero Nacional (BFN)
desde tres fuentes y la lleva por tres capas hasta un Data Warehouse con modelo estrella.

| Capa | Esquema | Qué guarda |
|---|---|---|
| Bronze | `bronze` | Copia cruda de lo recibido de cada fuente, por lote |
| Silver | `silver` | Datos limpios y validados, una fila por clave de negocio |
| Gold | `gold` | Data Warehouse: dimensiones y hechos (transacciones y saldos) |

## Fuentes

| Fuente | Archivo / base | Contenido |
|---|---|---|
| SQL Server | `BFN_Operacional` (backup del profesor) | Clientes, cuentas, monedas, tipos de transacción, saldos iniciales y transacciones |
| CSV | `data/02_TipoCambio.csv` | Tipo de cambio diario de USD y EUR a colones |
| Excel | `data/03_Sucursales.xlsx` (y su versión `data/03_Sucursales.csv`) | Catálogo de sucursales |

## Requisitos

- SQL Server 2025 (el backup de `BFN_Operacional` fue generado en esa versión).
- SQL Server Management Studio (SSMS).
- Copiar los archivos de `data/` a `C:\BFN\data\` (carpeta que el servicio de SQL Server pueda leer).

## Estructura

```
proyecto-bfn-medallion/
├── README.md
├── data/        archivos fuente (CSV y Excel)
├── sql/         scripts numerados en orden de ejecución
├── docs/        diagramas y documento técnico
└── entregables/ evidencias de las cargas
```