/* ETL 2 - FactTransacciones (incremental por IdRegistroOrigen, la PK de la fuente;
   IdTransaccion se guarda pero puede repetirse en la fuente).
   Filas sin fecha, tipo o moneda reconocibles no entran (JOIN); fechas futuras tampoco.
   Conserva el monto en moneda original y su equivalente en CRC con el tipo de cambio del día. */
USE BFN_DW;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CargarFactTransacciones
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.FactTransacciones
        (IdRegistroOrigen, IdTransaccion, NumeroReferencia, FechaKey, TipoTransaccionKey, CuentaOrigenKey, CuentaDestinoKey,
         ClienteKey, SucursalKey, MonedaKey, Estado, Monto, TipoCambioCRC, MontoCRC)
    SELECT t.IdRegistroOrigen,
           t.IdTransaccion,
           t.NumeroReferencia,
           df.FechaKey,
           tt.TipoTransaccionKey,
           co.CuentaKey,
           cd.CuentaKey,
           COALESCE(co.ClienteKey, cd.ClienteKey),
           su.SucursalKey,
           mo.MonedaKey,
           t.Estado,
           t.Monto,
           tc.TC,
           t.Monto * tc.TC
    FROM BFN_Stage.stg.Transaccion t
    CROSS APPLY (SELECT CAST(dbo.fn_ConvertirFecha(t.FechaTransaccion) AS DATE) AS Fecha) fx
    JOIN dbo.DimFecha            df ON df.Fecha = fx.Fecha
    JOIN dbo.DimTipoTransaccion  tt ON tt.IdTipoTransaccion = t.IdTipoTransaccion
    JOIN dbo.DimMoneda           mo ON mo.IdMoneda = t.IdMoneda
    LEFT JOIN dbo.DimCuenta      co ON co.IdCuenta = t.IdCuentaOrigen
    LEFT JOIN dbo.DimCuenta      cd ON cd.IdCuenta = t.IdCuentaDestino
    LEFT JOIN dbo.DimSucursal    su ON su.CodigoSucursal = t.CodigoSucursal
    CROSS APPLY (SELECT dbo.fn_TipoCambio(mo.CodigoISO, fx.Fecha) AS TC) tc
    WHERE fx.Fecha <= CAST(GETDATE() AS DATE)   -- fechas futuras no se cargan
      AND NOT EXISTS (SELECT 1 FROM dbo.FactTransacciones f WHERE f.IdRegistroOrigen = t.IdRegistroOrigen);
END
GO
