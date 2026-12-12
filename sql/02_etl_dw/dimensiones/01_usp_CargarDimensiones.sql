/* ETL 2 - BFN_Stage -> dimensiones de BFN_DW (incremental con MERGE por llave de negocio).
   Orden: Fecha, Moneda, TipoTransaccion, Sucursal, Cliente, Cuenta (Cuenta depende de las anteriores). */
USE BFN_DW;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CargarDimFecha
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ini DATE, @fin DATE;
    SELECT @ini = MIN(f), @fin = EOMONTH(MAX(f)) FROM (
        SELECT CAST(dbo.fn_ConvertirFecha(FechaTransaccion) AS DATE) FROM BFN_Stage.stg.Transaccion
        WHERE dbo.fn_ConvertirFecha(FechaTransaccion) <= GETDATE()
        UNION ALL SELECT FechaSaldoInicial FROM BFN_Stage.stg.SaldoInicial
        UNION ALL SELECT FechaTipoCambio  FROM BFN_Stage.stg.TipoCambio
        UNION ALL SELECT FechaApertura     FROM BFN_Stage.stg.Cuenta
    ) x(f);
    IF @ini IS NULL RETURN;
    SET @ini = DATEFROMPARTS(YEAR(@ini), MONTH(@ini), 1);

    ;WITH d AS (
        SELECT @ini AS Fecha
        UNION ALL SELECT DATEADD(DAY, 1, Fecha) FROM d WHERE Fecha < @fin
    )
    INSERT INTO dbo.DimFecha (FechaKey, Fecha, Anio, Trimestre, Mes, NombreMes, Dia, DiaSemana, EsFinMes)
    SELECT YEAR(Fecha) * 10000 + MONTH(Fecha) * 100 + DAY(Fecha),
           Fecha, YEAR(Fecha), DATEPART(QUARTER, Fecha), MONTH(Fecha),
           CHOOSE(MONTH(Fecha), 'Enero','Febrero','Marzo','Abril','Mayo','Junio','Julio',
                                'Agosto','Septiembre','Octubre','Noviembre','Diciembre'),
           DAY(Fecha),
           CHOOSE(DATEDIFF(DAY, '19000101', Fecha) % 7 + 1, 'Lunes','Martes','Miércoles','Jueves','Viernes','Sábado','Domingo'),
           CASE WHEN Fecha = EOMONTH(Fecha) THEN 1 ELSE 0 END
    FROM d
    WHERE NOT EXISTS (SELECT 1 FROM dbo.DimFecha f WHERE f.Fecha = d.Fecha)
    OPTION (MAXRECURSION 0);
END
GO
