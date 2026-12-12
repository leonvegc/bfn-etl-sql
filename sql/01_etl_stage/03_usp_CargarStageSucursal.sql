/* ETL 1 - 03_Sucursales.xlsx -> stg.Sucursal (MERGE por IdSucursal)
   Requiere el proveedor Microsoft.ACE.OLEDB.12.0 instalado en el servidor y
   'Ad Hoc Distributed Queries' habilitado (ver bloque de abajo, se corre una sola vez).
   Si alguien no tiene ACE: usar @UsarCsv = 1 con datos/03_Sucursales.csv (mismo contenido). */

-- Una sola vez por servidor:
-- EXEC sp_configure 'show advanced options', 1; RECONFIGURE;
-- EXEC sp_configure 'Ad Hoc Distributed Queries', 1; RECONFIGURE;
-- EXEC master.dbo.sp_MSset_oledb_prop N'Microsoft.ACE.OLEDB.12.0', N'AllowInProcess', 1;
-- EXEC master.dbo.sp_MSset_oledb_prop N'Microsoft.ACE.OLEDB.12.0', N'DynamicParameters', 1;
USE BFN_Stage;
GO
CREATE OR ALTER PROCEDURE stg.usp_CargarStageSucursal
    @RutaArchivo NVARCHAR(400),      -- .xlsx, o .csv si @UsarCsv = 1
    @UsarCsv     BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #suc (IdSucursal VARCHAR(20), CodigoSucursal VARCHAR(20), Nombre NVARCHAR(150),
                       Provincia NVARCHAR(100), Canton NVARCHAR(100), Estado VARCHAR(10));
    DECLARE @ruta NVARCHAR(400) = REPLACE(@RutaArchivo, '''', ''''''), @sql NVARCHAR(MAX);

    IF @UsarCsv = 1
        SET @sql = N'BULK INSERT #suc FROM ''' + @ruta + N'''
                     WITH (FIRSTROW = 2, FIELDTERMINATOR = '';'', ROWTERMINATOR = ''0x0a'', CODEPAGE = ''65001'');';
    ELSE
        SET @sql = N'INSERT INTO #suc
                     SELECT CAST(IdSucursal AS VARCHAR(20)), CodigoSucursal, Nombre, Provincia, Canton, Estado
                     FROM OPENROWSET(''Microsoft.ACE.OLEDB.12.0'',
                          ''Excel 12.0;Database=' + @ruta + N';HDR=YES'',
                          ''SELECT * FROM [Sheet1$]'');';
    EXEC sp_executesql @sql;

    MERGE stg.Sucursal AS d
    USING (SELECT CONVERT(INT, CONVERT(FLOAT, IdSucursal)) AS IdSucursal, LTRIM(RTRIM(CodigoSucursal)) AS CodigoSucursal,
                  Nombre, Provincia, Canton, REPLACE(Estado, CHAR(13), '') AS Estado
           FROM #suc WHERE IdSucursal IS NOT NULL) AS o
       ON d.IdSucursal = o.IdSucursal
    WHEN MATCHED THEN UPDATE SET d.CodigoSucursal = o.CodigoSucursal, d.Nombre = o.Nombre, d.Provincia = o.Provincia,
                                 d.Canton = o.Canton, d.Estado = o.Estado, d.FechaCarga = GETDATE()
    WHEN NOT MATCHED THEN INSERT (IdSucursal, CodigoSucursal, Nombre, Provincia, Canton, Estado)
                          VALUES (o.IdSucursal, o.CodigoSucursal, o.Nombre, o.Provincia, o.Canton, o.Estado);
END
GO
