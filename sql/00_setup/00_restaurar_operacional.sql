/* Restaurar BFN_Operacional desde el .bak
   1) Ajustar @ruta a la carpeta datos/ del repo en su máquina.
   2) Ejecutar FILELISTONLY para ver los nombres lógicos y ajustar los MOVE si difieren. */
DECLARE @bak NVARCHAR(400) = N'C:\ruta\al\repo\datos\BFN_Operacional.bak';

RESTORE FILELISTONLY FROM DISK = @bak;

-- Descomentar y ajustar nombres lógicos / rutas destino:
-- RESTORE DATABASE BFN_Operacional FROM DISK = @bak
-- WITH MOVE 'BFN_Operacional'     TO 'C:\SQLData\BFN_Operacional.mdf',
--      MOVE 'BFN_Operacional_log' TO 'C:\SQLData\BFN_Operacional_log.ldf',
--      REPLACE, RECOVERY;
GO
