/* ETL 1 - BFN_Operacional -> BFN_Stage (incremental)
   Catálogos: MERGE (inserta nuevos, actualiza cambios).
   Transacciones (por IdRegistroOrigen) y saldos iniciales: solo inserta los que aún no están en Stage. */
USE BFN_Stage;
GO
CREATE OR ALTER PROCEDURE stg.usp_CargarStageOperacional
AS
BEGIN
    SET NOCOUNT ON;

    MERGE stg.Moneda AS d
    USING BFN_Operacional.dbo.Moneda AS o ON d.IdMoneda = o.IdMoneda
    WHEN MATCHED THEN UPDATE SET d.CodigoISO = o.CodigoISO, d.Nombre = o.Nombre, d.EsBase = o.EsBase, d.FechaCarga = GETDATE()
    WHEN NOT MATCHED THEN INSERT (IdMoneda, CodigoISO, Nombre, EsBase)
                          VALUES (o.IdMoneda, o.CodigoISO, o.Nombre, o.EsBase);

    MERGE stg.TipoTransaccion AS d
    USING BFN_Operacional.dbo.TipoTransaccion AS o ON d.IdTipoTransaccion = o.IdTipoTransaccion
    WHEN MATCHED THEN UPDATE SET d.Codigo = o.Codigo, d.Nombre = o.Nombre, d.RequiereDestino = o.RequiereDestino,
                                 d.NaturalezaOrigen = o.NaturalezaOrigen, d.NaturalezaDestino = o.NaturalezaDestino,
                                 d.FechaCarga = GETDATE()
    WHEN NOT MATCHED THEN INSERT (IdTipoTransaccion, Codigo, Nombre, RequiereDestino, NaturalezaOrigen, NaturalezaDestino)
                          VALUES (o.IdTipoTransaccion, o.Codigo, o.Nombre, o.RequiereDestino, o.NaturalezaOrigen, o.NaturalezaDestino);

    MERGE stg.Cliente AS d
    USING BFN_Operacional.dbo.Cliente AS o ON d.IdCliente = o.IdCliente
    WHEN MATCHED THEN UPDATE SET d.Identificacion = o.Identificacion, d.Nombre = o.Nombre, d.Apellido = o.Apellido,
                                 d.Correo = o.Correo, d.Telefono = o.Telefono, d.FechaNacimiento = o.FechaNacimiento,
                                 d.FechaRegistro = o.FechaRegistro, d.Estado = o.Estado, d.FechaCarga = GETDATE()
    WHEN NOT MATCHED THEN INSERT (IdCliente, Identificacion, Nombre, Apellido, Correo, Telefono, FechaNacimiento, FechaRegistro, Estado)
                          VALUES (o.IdCliente, o.Identificacion, o.Nombre, o.Apellido, o.Correo, o.Telefono, o.FechaNacimiento, o.FechaRegistro, o.Estado);

    MERGE stg.Cuenta AS d
    USING BFN_Operacional.dbo.Cuenta AS o ON d.IdCuenta = o.IdCuenta
    WHEN MATCHED THEN UPDATE SET d.NumeroCuenta = o.NumeroCuenta, d.IdCliente = o.IdCliente, d.CodigoSucursal = o.CodigoSucursal,
                                 d.IdMoneda = o.IdMoneda, d.TipoCuenta = o.TipoCuenta, d.FechaApertura = o.FechaApertura,
                                 d.Estado = o.Estado, d.FechaCarga = GETDATE()
    WHEN NOT MATCHED THEN INSERT (IdCuenta, NumeroCuenta, IdCliente, CodigoSucursal, IdMoneda, TipoCuenta, FechaApertura, Estado)
                          VALUES (o.IdCuenta, o.NumeroCuenta, o.IdCliente, o.CodigoSucursal, o.IdMoneda, o.TipoCuenta, o.FechaApertura, o.Estado);

    INSERT INTO stg.SaldoInicial (IdSaldoInicial, IdCuenta, FechaSaldoInicial, SaldoInicial, IdMoneda)
    SELECT o.IdSaldoInicial, o.IdCuenta, o.FechaSaldoInicial, o.SaldoInicial, o.IdMoneda
    FROM BFN_Operacional.dbo.SaldoInicialCuenta o
    WHERE NOT EXISTS (SELECT 1 FROM stg.SaldoInicial s WHERE s.IdSaldoInicial = o.IdSaldoInicial);

    INSERT INTO stg.Transaccion (IdTransaccion, IdRegistroOrigen, IdCuentaOrigen, IdCuentaDestino, CodigoSucursal,
                                 IdTipoTransaccion, IdMoneda, FechaTransaccion, FechaRegistro, Monto,
                                 Descripcion, NumeroReferencia, Estado)
    SELECT o.IdTransaccion, o.IdRegistroOrigen, o.IdCuentaOrigen, o.IdCuentaDestino, o.CodigoSucursal,
           o.IdTipoTransaccion, o.IdMoneda, o.FechaTransaccion, o.FechaRegistro, o.Monto,
           o.Descripcion, o.NumeroReferencia, o.Estado
    FROM BFN_Operacional.dbo.Transaccion o
    WHERE NOT EXISTS (SELECT 1 FROM stg.Transaccion s WHERE s.IdRegistroOrigen = o.IdRegistroOrigen);
END
GO
