/* ETL 1 - 02_TipoCambio.csv -> stg.TipoCambio (incremental por FechaTipoCambio + CodigoMoneda)
   La ruta es la del archivo visto DESDE el servidor SQL. */
USE BFN_Stage;
GO
CREATE OR ALTER PROCEDURE stg.usp_CargarStageTipoCambio
    @RutaArchivo NVARCHAR(400)   -- ej: N'C:\repos\bfn-etl-sql\datos\02_TipoCambio.csv'
AS
BEGIN
    SET NOCOUNT ON;

    CREATE TABLE #tc (
        FechaTipoCambio VARCHAR(20), CodigoMoneda VARCHAR(10), TipoCambioCRC VARCHAR(30),
        Fuente VARCHAR(100), Referencia VARCHAR(100)
    );

    DECLARE @sql NVARCHAR(MAX) = N'
        BULK INSERT #tc FROM ''' + REPLACE(@RutaArchivo, '''', '''''') + N'''
        WITH (FIRSTROW = 2, FIELDTERMINATOR = '';'', ROWTERMINATOR = ''0x0a'', CODEPAGE = ''65001'', TABLOCK);';
    EXEC sp_executesql @sql;

    INSERT INTO stg.TipoCambio (FechaTipoCambio, CodigoMoneda, TipoCambioCRC, Fuente, Referencia)
    SELECT CONVERT(DATE, t.FechaTipoCambio, 23),
           LTRIM(RTRIM(t.CodigoMoneda)),
           CONVERT(DECIMAL(18,4), t.TipoCambioCRC),
           t.Fuente,
           REPLACE(t.Referencia, CHAR(13), '')
    FROM #tc t
    WHERE NOT EXISTS (SELECT 1 FROM stg.TipoCambio s
                      WHERE s.FechaTipoCambio = CONVERT(DATE, t.FechaTipoCambio, 23)
                        AND s.CodigoMoneda   = LTRIM(RTRIM(t.CodigoMoneda)));
END
GO
