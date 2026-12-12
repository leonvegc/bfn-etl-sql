/* Ejecución completa: ETL 1 (fuentes -> Stage) y ETL 2 (Stage -> DW).
   Requisitos: haber corrido sql/00_setup y creado los procedimientos de 01_etl_stage y 02_etl_dw.
   Ajustar @Datos a la carpeta datos/ del repo (ruta vista desde el servidor SQL).
   Se puede ejecutar varias veces: la carga es incremental y no duplica. */
DECLARE @Datos NVARCHAR(300) = N'C:\ruta\al\repo\datos\';
DECLARE @csvTC NVARCHAR(400)  = @Datos + N'02_TipoCambio.csv',
        @xlsx  NVARCHAR(400)  = @Datos + N'03_Sucursales.xlsx',
        @csvSu NVARCHAR(400)  = @Datos + N'03_Sucursales.csv';

PRINT '== ETL 1: Operacional -> Stage ==';
EXEC BFN_Stage.stg.usp_CargarStageOperacional;
EXEC BFN_Stage.stg.usp_CargarStageTipoCambio @RutaArchivo = @csvTC;
EXEC BFN_Stage.stg.usp_CargarStageSucursal   @RutaArchivo = @xlsx;               -- con driver ACE
-- EXEC BFN_Stage.stg.usp_CargarStageSucursal @RutaArchivo = @csvSu, @UsarCsv = 1; -- sin driver ACE

PRINT '== ETL 2: Stage -> DW ==';
EXEC BFN_DW.dbo.usp_CargarDimensiones;
EXEC BFN_DW.dbo.usp_CargarFactTransacciones;
EXEC BFN_DW.dbo.usp_CargarFactSaldosCuenta;

-- Conteos para evidencia
SELECT 'stg.Transaccion' AS Tabla, COUNT(*) AS Filas FROM BFN_Stage.stg.Transaccion
UNION ALL SELECT 'stg.TipoCambio',        COUNT(*) FROM BFN_Stage.stg.TipoCambio
UNION ALL SELECT 'stg.Sucursal',          COUNT(*) FROM BFN_Stage.stg.Sucursal
UNION ALL SELECT 'DimCliente',            COUNT(*) FROM BFN_DW.dbo.DimCliente
UNION ALL SELECT 'DimCuenta',             COUNT(*) FROM BFN_DW.dbo.DimCuenta
UNION ALL SELECT 'DimSucursal',           COUNT(*) FROM BFN_DW.dbo.DimSucursal
UNION ALL SELECT 'DimFecha',              COUNT(*) FROM BFN_DW.dbo.DimFecha
UNION ALL SELECT 'FactTransacciones',     COUNT(*) FROM BFN_DW.dbo.FactTransacciones
UNION ALL SELECT 'FactSaldosCuenta',      COUNT(*) FROM BFN_DW.dbo.FactSaldosCuenta;
GO
