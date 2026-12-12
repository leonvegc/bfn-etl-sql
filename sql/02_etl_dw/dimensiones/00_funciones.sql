/* Tipo de cambio a CRC para una moneda y fecha.
   CRC = 1. Si no hay TC ese día usa el último anterior; si no existe anterior, el primero posterior.
   Devuelve NULL si la moneda no tiene tipos de cambio (ej. GBP). */
USE BFN_DW;
GO
CREATE OR ALTER FUNCTION dbo.fn_TipoCambio (@CodigoISO CHAR(3), @Fecha DATE)
RETURNS DECIMAL(18,4)
AS
BEGIN
    IF @CodigoISO = 'CRC' RETURN 1;
    DECLARE @tc DECIMAL(18,4);
    SELECT TOP 1 @tc = TipoCambioCRC FROM BFN_Stage.stg.TipoCambio
    WHERE CodigoMoneda = @CodigoISO AND FechaTipoCambio <= @Fecha
    ORDER BY FechaTipoCambio DESC;
    IF @tc IS NULL
        SELECT TOP 1 @tc = TipoCambioCRC FROM BFN_Stage.stg.TipoCambio
        WHERE CodigoMoneda = @CodigoISO AND FechaTipoCambio > @Fecha
        ORDER BY FechaTipoCambio ASC;
    RETURN @tc;
END
GO
/* FechaTransaccion viene como texto en la fuente con formatos mixtos:
   'yyyy-mm-dd hh:mi:ss', 'dd/mm/yyyy hh:mi:ss' y 'mm-dd-yyyy'. Devuelve NULL si no se reconoce. */
CREATE OR ALTER FUNCTION dbo.fn_ConvertirFecha (@Texto VARCHAR(30))
RETURNS DATETIME2(0)
AS
BEGIN
    RETURN COALESCE(TRY_CONVERT(DATETIME2(0), @Texto, 120),
                    TRY_CONVERT(DATETIME2(0), @Texto, 103),
                    TRY_CONVERT(DATETIME2(0), @Texto, 110));
END
GO
