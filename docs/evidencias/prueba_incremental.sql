/* Prueba de carga incremental (FactTransacciones y FactSaldosCuenta).
   1) Muestra el estado ANTES.
   2) Inserta UNA transacción aprobada nueva en la fuente (BFN_Operacional):
      depósito de 50 000 CRC a la cuenta 100001 el 20/01/2026 (enero 2026 = último período cargado).
      Si ya existe (referencia REF-PRUEBA-INC-01), no la vuelve a insertar.
   3) Corre el ETL (Stage -> dimensiones -> hechos). Los CSV/Excel no cambian, por eso no se recargan.
   4) Muestra el estado DESPUÉS: FactTransacciones +1, FactSaldosCuenta sigue en 3900 y el saldo de
      enero 2026 de la cuenta 100001 sube exactamente 50 000. */
SET NOCOUNT ON;

PRINT '== Servidor y fecha de la prueba ==';
SELECT @@SERVERNAME AS Servidor, CONVERT(VARCHAR(19), GETDATE(), 120) AS Fecha;

PRINT '== ANTES ==';
SELECT 'FactTransacciones' AS Tabla, COUNT(*) AS Filas FROM BFN_DW.dbo.FactTransacciones
UNION ALL SELECT 'FactSaldosCuenta', COUNT(*) FROM BFN_DW.dbo.FactSaldosCuenta;

SELECT c.IdCuenta, f.PeriodoKey, f.SaldoInicial, f.TotalCreditos, f.TotalDebitos, f.SaldoFinal, f.CantidadMovimientos
INTO #antes
FROM BFN_DW.dbo.FactSaldosCuenta f JOIN BFN_DW.dbo.DimCuenta c ON c.CuentaKey = f.CuentaKey
WHERE c.IdCuenta = 100001 AND f.PeriodoKey = 20260131;
SELECT * FROM #antes;

PRINT '== Insercion en la fuente ==';
IF NOT EXISTS (SELECT 1 FROM BFN_Operacional.dbo.Transaccion WHERE NumeroReferencia = 'REF-PRUEBA-INC-01')
BEGIN
    INSERT INTO BFN_Operacional.dbo.Transaccion
        (IdTransaccion, IdCuentaOrigen, IdCuentaDestino, CodigoSucursal, IdTipoTransaccion, IdMoneda,
         FechaTransaccion, FechaRegistro, Monto, Descripcion, NumeroReferencia, Estado)
    SELECT MAX(IdTransaccion) + 1, 100001, NULL, 'SJ-001', 1, 1,
           '2026-01-20 10:00:00', '2026-01-20 10:00:00', 50000, 'Prueba carga incremental', 'REF-PRUEBA-INC-01', 'A'
    FROM BFN_Operacional.dbo.Transaccion;
    PRINT 'Insertada la transaccion REF-PRUEBA-INC-01';
END
ELSE PRINT 'La transaccion REF-PRUEBA-INC-01 ya existia: no se inserta de nuevo';

SELECT IdRegistroOrigen, IdTransaccion, IdCuentaOrigen, FechaTransaccion, Monto, Estado
FROM BFN_Operacional.dbo.Transaccion WHERE NumeroReferencia = 'REF-PRUEBA-INC-01';

PRINT '== ETL ==';
EXEC BFN_Stage.stg.usp_CargarStageOperacional;
EXEC BFN_DW.dbo.usp_CargarDimensiones;
EXEC BFN_DW.dbo.usp_CargarFactTransacciones;
EXEC BFN_DW.dbo.usp_CargarFactSaldosCuenta;

PRINT '== DESPUES ==';
SELECT 'FactTransacciones' AS Tabla, COUNT(*) AS Filas FROM BFN_DW.dbo.FactTransacciones
UNION ALL SELECT 'FactSaldosCuenta', COUNT(*) FROM BFN_DW.dbo.FactSaldosCuenta;

SELECT f.IdRegistroOrigen, f.FechaKey, f.Estado, f.Monto, f.TipoCambioCRC, f.MontoCRC
FROM BFN_DW.dbo.FactTransacciones f
JOIN BFN_Stage.stg.Transaccion t ON t.IdRegistroOrigen = f.IdRegistroOrigen
WHERE t.NumeroReferencia = 'REF-PRUEBA-INC-01';

SELECT c.IdCuenta, f.PeriodoKey, f.SaldoInicial, f.TotalCreditos, f.TotalDebitos, f.SaldoFinal, f.CantidadMovimientos,
       f.SaldoFinal - a.SaldoFinal AS DiferenciaSaldoFinal
FROM BFN_DW.dbo.FactSaldosCuenta f
JOIN BFN_DW.dbo.DimCuenta c ON c.CuentaKey = f.CuentaKey
JOIN #antes a ON a.IdCuenta = c.IdCuenta AND a.PeriodoKey = f.PeriodoKey;
