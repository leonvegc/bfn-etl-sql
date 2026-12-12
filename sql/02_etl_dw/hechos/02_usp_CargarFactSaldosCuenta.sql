/* ETL 2 - FactSaldosCuenta: saldo por cuenta y mes (incremental).
   Reglas:
   - Solo transacciones aprobadas (Estado = 'A').
   - Cada transacción genera un movimiento para la cuenta origen y, si tiene destino
     (transferencias), otro para la cuenta destino. El signo sale de NaturalezaOrigen /
     NaturalezaDestino del tipo de transacción (C = crédito suma, D = débito resta).
   - Los movimientos se expresan en la moneda de la cuenta (si la transacción viene en otra
     moneda se convierte vía CRC con el TC del día).
   - Saldo inicial del primer período = stg.SaldoInicial; siguientes = saldo final del mes anterior.
   - SaldoCRC con el tipo de cambio de cierre (último día del mes).
   Incremental: por cuenta se recalcula desde el último período ya cargado (inclusive) en adelante,
   tomando como base el SaldoInicial guardado de ese período; los meses anteriores no se tocan.
   Ejecutar DESPUÉS de dbo.usp_CargarDimensiones. */
USE BFN_DW;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CargarFactSaldosCuenta
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Hoy DATE = CAST(GETDATE() AS DATE);
    -- Transacciones con fecha ya convertida (texto con formatos mixtos en la fuente)
    SELECT t.*, CAST(dbo.fn_ConvertirFecha(t.FechaTransaccion) AS DATE) AS Fecha
    INTO #trx
    FROM BFN_Stage.stg.Transaccion t
    WHERE t.Estado = 'A'
      AND dbo.fn_ConvertirFecha(t.FechaTransaccion) IS NOT NULL
      AND dbo.fn_ConvertirFecha(t.FechaTransaccion) <= GETDATE();

    DECLARE @UltimoPeriodo DATE = (SELECT EOMONTH(MAX(Fecha)) FROM #trx);
    IF @UltimoPeriodo IS NULL RETURN;

    -- 1) Cuentas con su punto de partida
    SELECT c.IdCuenta, dc.CuentaKey, dm.MonedaKey, m.CodigoISO,
           si.FechaSaldoInicial, ISNULL(si.SaldoInicial, 0) AS SaldoInicialOrigen,
           ult.Fecha AS UltimoCargado, ult.SaldoInicial AS SaldoInicialUltimo
    INTO #cta
    FROM BFN_Stage.stg.Cuenta c
    JOIN dbo.DimCuenta dc ON dc.IdCuenta = c.IdCuenta
    JOIN dbo.DimMoneda dm ON dm.IdMoneda = c.IdMoneda
    JOIN BFN_Stage.stg.Moneda m ON m.IdMoneda = c.IdMoneda
    OUTER APPLY (SELECT TOP 1 s.FechaSaldoInicial, s.SaldoInicial
                 FROM BFN_Stage.stg.SaldoInicial s
                 WHERE s.IdCuenta = c.IdCuenta ORDER BY s.FechaSaldoInicial) si
    OUTER APPLY (SELECT TOP 1 df.Fecha, f.SaldoInicial
                 FROM dbo.FactSaldosCuenta f JOIN dbo.DimFecha df ON df.FechaKey = f.PeriodoKey
                 WHERE f.CuentaKey = dc.CuentaKey ORDER BY f.PeriodoKey DESC) ult;

    ALTER TABLE #cta ADD Desde DATE, Base DECIMAL(18,4), FechaMinMov DATE;
    UPDATE #cta SET
        Desde = COALESCE(UltimoCargado, EOMONTH(FechaSaldoInicial), (SELECT EOMONTH(MIN(Fecha)) FROM #trx)),
        Base  = COALESCE(SaldoInicialUltimo, SaldoInicialOrigen);
    UPDATE #cta SET
        FechaMinMov = CASE WHEN UltimoCargado IS NULL AND FechaSaldoInicial IS NOT NULL THEN FechaSaldoInicial
                           ELSE DATEADD(DAY, 1, EOMONTH(Desde, -1)) END;

    -- 2) Movimientos aprobados, dos por transferencia, en moneda de la cuenta
    ;WITH lado AS (
        SELECT t.IdCuentaOrigen AS IdCuenta, t.Fecha, t.Monto, t.IdMoneda,
               UPPER(LEFT(tt.NaturalezaOrigen, 1)) AS Nat
        FROM #trx t
        JOIN BFN_Stage.stg.TipoTransaccion tt ON tt.IdTipoTransaccion = t.IdTipoTransaccion
        WHERE t.IdCuentaOrigen IS NOT NULL
        UNION ALL
        SELECT t.IdCuentaDestino, t.Fecha, t.Monto, t.IdMoneda,
               UPPER(LEFT(tt.NaturalezaDestino, 1))
        FROM #trx t
        JOIN BFN_Stage.stg.TipoTransaccion tt ON tt.IdTipoTransaccion = t.IdTipoTransaccion
        WHERE t.IdCuentaDestino IS NOT NULL
    )
    SELECT l.IdCuenta,
           l.Fecha,
           l.Nat,
           CASE WHEN l.IdMoneda = mc.IdMoneda THEN l.Monto
                ELSE l.Monto * dbo.fn_TipoCambio(mt.CodigoISO, l.Fecha)
                             / NULLIF(dbo.fn_TipoCambio(mc.CodigoISO, l.Fecha), 0)
           END AS MontoCuenta
    INTO #mov
    FROM lado l
    JOIN BFN_Stage.stg.Cuenta c  ON c.IdCuenta = l.IdCuenta
    JOIN BFN_Stage.stg.Moneda mc ON mc.IdMoneda = c.IdMoneda
    JOIN BFN_Stage.stg.Moneda mt ON mt.IdMoneda = l.IdMoneda;

    -- 3) Períodos a (re)calcular por cuenta y totales del mes
    SELECT a.CuentaKey, a.MonedaKey, a.CodigoISO, a.Base, p.Fecha AS Periodo, p.FechaKey,
           ISNULL(SUM(CASE WHEN m.Nat IN ('C', '+') THEN m.MontoCuenta END), 0) AS Creditos,
           ISNULL(SUM(CASE WHEN m.Nat IN ('D', '-') THEN m.MontoCuenta END), 0) AS Debitos,
           COUNT(m.IdCuenta) AS Movs
    INTO #per
    FROM #cta a
    JOIN dbo.DimFecha p ON p.EsFinMes = 1 AND p.Fecha BETWEEN a.Desde AND @UltimoPeriodo
    LEFT JOIN #mov m ON m.IdCuenta = a.IdCuenta
                    AND EOMONTH(m.Fecha) = p.Fecha
                    AND m.Fecha >= a.FechaMinMov
    GROUP BY a.CuentaKey, a.MonedaKey, a.CodigoISO, a.Base, p.Fecha, p.FechaKey;

    -- 4) Saldos acumulados y carga (MERGE: no duplica, actualiza el período abierto)
    ;WITH s AS (
        SELECT *,
               Base + SUM(Creditos - Debitos) OVER (PARTITION BY CuentaKey ORDER BY Periodo
                                                    ROWS UNBOUNDED PRECEDING) AS SaldoFinal
        FROM #per
    ), r AS (
        SELECT s.CuentaKey, s.FechaKey AS PeriodoKey, s.MonedaKey,
               s.SaldoFinal - (s.Creditos - s.Debitos) AS SaldoInicial,
               s.Creditos, s.Debitos, s.SaldoFinal, s.Movs,
               dbo.fn_TipoCambio(s.CodigoISO, s.Periodo) AS TC
        FROM s
    )
    MERGE dbo.FactSaldosCuenta AS d
    USING r ON d.CuentaKey = r.CuentaKey AND d.PeriodoKey = r.PeriodoKey
    WHEN MATCHED THEN UPDATE SET
        d.SaldoInicial = r.SaldoInicial, d.TotalCreditos = r.Creditos, d.TotalDebitos = r.Debitos,
        d.SaldoFinal = r.SaldoFinal, d.TipoCambioCierre = r.TC,
        d.SaldoInicialCRC = r.SaldoInicial * r.TC, d.SaldoFinalCRC = r.SaldoFinal * r.TC,
        d.CantidadMovimientos = r.Movs, d.FechaCarga = GETDATE()
    WHEN NOT MATCHED THEN INSERT
        (CuentaKey, PeriodoKey, MonedaKey, SaldoInicial, TotalCreditos, TotalDebitos, SaldoFinal,
         TipoCambioCierre, SaldoInicialCRC, SaldoFinalCRC, CantidadMovimientos)
        VALUES (r.CuentaKey, r.PeriodoKey, r.MonedaKey, r.SaldoInicial, r.Creditos, r.Debitos, r.SaldoFinal,
                r.TC, r.SaldoInicial * r.TC, r.SaldoFinal * r.TC, r.Movs);
END
GO
