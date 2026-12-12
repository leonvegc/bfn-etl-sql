# BFN ETL – Proyecto 02 (ISW-623 Bases de Datos Avanzadas)

ETL del Banco Financiero Nacional hecho **solo con T-SQL** (sin SSIS).
Arquitectura de 3 capas: `BFN_Operacional` → `BFN_Stage` → `BFN_DW`.

Alcance acordado:
- Solo carga de datos (sin validaciones, rechazos ni auditoría).
- Carga **incremental**: ejecutar varias veces no duplica registros.
- Dimensiones: Fecha, Moneda, TipoTransaccion, Sucursal, Cliente, Cuenta.
- Hechos: `FactTransacciones` y `FactSaldosCuenta` (por cuenta y mes).

## Estructura
```
datos/                      Fuentes: .bak, TipoCambio.csv, Sucursales.xlsx
sql/00_setup/               Restaurar BFN_Operacional, crear BFN_Stage y BFN_DW
sql/01_etl_stage/           ETL 1: fuente -> Stage (BD, CSV, Excel)
sql/02_etl_dw/dimensiones/  ETL 2: Stage -> dimensiones
sql/02_etl_dw/hechos/       ETL 2: Stage -> hechos
sql/99_ejecutar_todo.sql    Orquestación (ETL 1 y luego ETL 2)
docs/                       Diagramas, documento técnico, evidencias
```

## Cómo ejecutar
1. Restaurar `datos/BFN_Operacional.bak` (`sql/00_setup/00_restaurar_operacional.sql`).
2. Ajustar la ruta de la carpeta `datos/` en los scripts de carga de CSV/Excel.
3. Ejecutar los scripts en orden numérico, o `sql/99_ejecutar_todo.sql`.

## Equipo y responsabilidades
| Integrante | Responsabilidad |
|---|---|
| 1 | BFN_Stage + ETL 1 (BD, CSV y Excel → Stage) |
| 2 | BFN_DW (DDL) + carga de dimensiones |
| 3 | FactTransacciones |
| 4 | FactSaldosCuenta + orquestación + documentación |

## Flujo de trabajo
- `main` protegido; cada quien trabaja en `feature/<tema>` y abre un Pull Request.
- Convención de nombres de scripts: `NN_descripcion.sql` (el número define el orden).
