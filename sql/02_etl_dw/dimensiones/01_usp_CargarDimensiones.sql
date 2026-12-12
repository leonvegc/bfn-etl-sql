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
CREATE OR ALTER PROCEDURE dbo.usp_CargarDimensiones
AS
BEGIN
    SET NOCOUNT ON;

    EXEC dbo.usp_CargarDimFecha;

    MERGE dbo.DimMoneda AS d
    USING BFN_Stage.stg.Moneda AS s ON d.IdMoneda = s.IdMoneda
    WHEN MATCHED THEN UPDATE SET d.CodigoISO = s.CodigoISO, d.Nombre = s.Nombre, d.EsBase = s.EsBase
    WHEN NOT MATCHED THEN INSERT (IdMoneda, CodigoISO, Nombre, EsBase) VALUES (s.IdMoneda, s.CodigoISO, s.Nombre, s.EsBase);

    MERGE dbo.DimTipoTransaccion AS d
    USING BFN_Stage.stg.TipoTransaccion AS s ON d.IdTipoTransaccion = s.IdTipoTransaccion
    WHEN MATCHED THEN UPDATE SET d.Codigo = s.Codigo, d.Nombre = s.Nombre, d.RequiereDestino = s.RequiereDestino,
                                 d.NaturalezaOrigen = s.NaturalezaOrigen, d.NaturalezaDestino = s.NaturalezaDestino
    WHEN NOT MATCHED THEN INSERT (IdTipoTransaccion, Codigo, Nombre, RequiereDestino, NaturalezaOrigen, NaturalezaDestino)
                          VALUES (s.IdTipoTransaccion, s.Codigo, s.Nombre, s.RequiereDestino, s.NaturalezaOrigen, s.NaturalezaDestino);

    -- Sucursales del Excel + códigos que aparezcan en cuentas/transacciones y no estén en el Excel
    MERGE dbo.DimSucursal AS d
    USING (
        SELECT CodigoSucursal, IdSucursal, Nombre, Provincia, Canton, Estado FROM BFN_Stage.stg.Sucursal
        UNION
        SELECT x.CodigoSucursal, NULL, 'Sin definir', NULL, NULL, NULL
        FROM (SELECT CodigoSucursal FROM BFN_Stage.stg.Cuenta
              UNION SELECT CodigoSucursal FROM BFN_Stage.stg.Transaccion) x
        WHERE x.CodigoSucursal IS NOT NULL
          AND NOT EXISTS (SELECT 1 FROM BFN_Stage.stg.Sucursal s WHERE s.CodigoSucursal = x.CodigoSucursal)
    ) AS s ON d.CodigoSucursal = s.CodigoSucursal
    WHEN MATCHED THEN UPDATE SET d.IdSucursal = s.IdSucursal, d.Nombre = s.Nombre, d.Provincia = s.Provincia,
                                 d.Canton = s.Canton, d.Estado = s.Estado
    WHEN NOT MATCHED THEN INSERT (CodigoSucursal, IdSucursal, Nombre, Provincia, Canton, Estado)
                          VALUES (s.CodigoSucursal, s.IdSucursal, s.Nombre, s.Provincia, s.Canton, s.Estado);

    MERGE dbo.DimCliente AS d
    USING BFN_Stage.stg.Cliente AS s ON d.IdCliente = s.IdCliente
    WHEN MATCHED THEN UPDATE SET d.Identificacion = s.Identificacion,
                                 d.NombreCompleto = LTRIM(RTRIM(CONCAT(s.Nombre, ' ', s.Apellido))),
                                 d.Correo = s.Correo, d.Telefono = s.Telefono,
                                 d.FechaNacimiento = s.FechaNacimiento, d.Estado = s.Estado
    WHEN NOT MATCHED THEN INSERT (IdCliente, Identificacion, NombreCompleto, Correo, Telefono, FechaNacimiento, Estado)
                          VALUES (s.IdCliente, s.Identificacion, LTRIM(RTRIM(CONCAT(s.Nombre, ' ', s.Apellido))),
                                  s.Correo, s.Telefono, s.FechaNacimiento, s.Estado);

    MERGE dbo.DimCuenta AS d
    USING (
        SELECT c.IdCuenta, c.NumeroCuenta, c.TipoCuenta, c.FechaApertura, c.Estado,
               cl.ClienteKey, su.SucursalKey, mo.MonedaKey
        FROM BFN_Stage.stg.Cuenta c
        LEFT JOIN dbo.DimCliente  cl ON cl.IdCliente      = c.IdCliente
        LEFT JOIN dbo.DimSucursal su ON su.CodigoSucursal = c.CodigoSucursal
        LEFT JOIN dbo.DimMoneda   mo ON mo.IdMoneda       = c.IdMoneda
    ) AS s ON d.IdCuenta = s.IdCuenta
    WHEN MATCHED THEN UPDATE SET d.NumeroCuenta = s.NumeroCuenta, d.TipoCuenta = s.TipoCuenta,
                                 d.FechaApertura = s.FechaApertura, d.Estado = s.Estado,
                                 d.ClienteKey = s.ClienteKey, d.SucursalKey = s.SucursalKey, d.MonedaKey = s.MonedaKey
    WHEN NOT MATCHED THEN INSERT (IdCuenta, NumeroCuenta, TipoCuenta, FechaApertura, Estado, ClienteKey, SucursalKey, MonedaKey)
                          VALUES (s.IdCuenta, s.NumeroCuenta, s.TipoCuenta, s.FechaApertura, s.Estado,
                                  s.ClienteKey, s.SucursalKey, s.MonedaKey);
END
GO
