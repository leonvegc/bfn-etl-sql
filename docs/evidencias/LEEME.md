# Evidencias de ejecución del ETL

| Archivo | Qué muestra |
|---|---|
| `01_carga_inicial.txt` | Primera ejecución de `sql/99_ejecutar_todo.sql` con las bases recién creadas. |
| `02_segunda_ejecucion.txt` | Segunda ejecución de `99_ejecutar_todo.sql`: los conteos no cambian (la carga es incremental y no duplica). |
| `03_carga_incremental.txt` | Salida de `prueba_incremental.sql`: se inserta una transacción aprobada nueva en `BFN_Operacional` (depósito de 50 000 CRC a la cuenta 100001, 20/01/2026), se corre el ETL y `FactTransacciones` sube de 4997 a 4998, `FactSaldosCuenta` sigue en 3900 y el saldo final de enero 2026 de esa cuenta sube exactamente 50 000. |
| `prueba_incremental.sql` | Script de la prueba incremental. Si la transacción de prueba ya existe, no la vuelve a insertar. |

Conteos esperados después de la carga inicial: DimCliente 200, DimCuenta 300, DimSucursal 11, FactTransacciones 4997, FactSaldosCuenta 3900 (300 cuentas x 13 meses, enero 2025 a enero 2026).
