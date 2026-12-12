/* BFN_Stage: copia de las fuentes, sin transformar. Columnas y tipos de BFN_Operacional
   (la tabla origen de saldos se llama SaldoInicialCuenta). */
IF DB_ID('BFN_Stage') IS NULL CREATE DATABASE BFN_Stage;
GO
USE BFN_Stage;
GO
IF SCHEMA_ID('stg') IS NULL EXEC('CREATE SCHEMA stg');
GO
CREATE TABLE stg.Cliente (
    IdCliente        INT          NOT NULL PRIMARY KEY,
    Identificacion   VARCHAR(50)  NULL,
    Nombre           VARCHAR(100) NULL,
    Apellido         VARCHAR(100) NULL,
    Correo           VARCHAR(150) NULL,
    Telefono         VARCHAR(50)  NULL,
    FechaNacimiento  DATE         NULL,
    FechaRegistro    DATETIME2    NULL,
    Estado           VARCHAR(10)  NULL,
    FechaCarga       DATETIME     NOT NULL DEFAULT GETDATE()
);
CREATE TABLE stg.Moneda (
    IdMoneda   INT          NOT NULL PRIMARY KEY,
    CodigoISO  CHAR(3)      NULL,
    Nombre     VARCHAR(100) NULL,
    EsBase     BIT          NULL,
    FechaCarga DATETIME     NOT NULL DEFAULT GETDATE()
);
CREATE TABLE stg.TipoTransaccion (
    IdTipoTransaccion INT          NOT NULL PRIMARY KEY,
    Codigo            VARCHAR(30)  NULL,
    Nombre            VARCHAR(100) NULL,
    RequiereDestino   BIT          NULL,
    NaturalezaOrigen  VARCHAR(10)  NULL,   -- D/C (débito/crédito)
    NaturalezaDestino VARCHAR(10)  NULL,
    FechaCarga        DATETIME     NOT NULL DEFAULT GETDATE()
);
CREATE TABLE stg.Cuenta (
    IdCuenta       BIGINT       NOT NULL PRIMARY KEY,
    NumeroCuenta   VARCHAR(50)  NULL,
    IdCliente      INT          NULL,
    CodigoSucursal VARCHAR(20)  NULL,
    IdMoneda       INT          NULL,
    TipoCuenta     VARCHAR(50)  NULL,
    FechaApertura  DATE         NULL,
    Estado         VARCHAR(10)  NULL,
    FechaCarga     DATETIME     NOT NULL DEFAULT GETDATE()
);
CREATE TABLE stg.SaldoInicial (
    IdSaldoInicial    BIGINT         NOT NULL PRIMARY KEY,
    IdCuenta          BIGINT         NULL,
    FechaSaldoInicial DATE           NULL,
    SaldoInicial      DECIMAL(18,4)  NULL,
    IdMoneda          INT            NULL,
    FechaCarga        DATETIME       NOT NULL DEFAULT GETDATE()
);
CREATE TABLE stg.Transaccion (
    IdRegistroOrigen  BIGINT         NOT NULL PRIMARY KEY,   -- PK en la fuente
    IdTransaccion     BIGINT         NULL,                   -- en la fuente puede repetirse
    IdCuentaOrigen    BIGINT         NULL,
    IdCuentaDestino   BIGINT         NULL,
    CodigoSucursal    VARCHAR(20)    NULL,
    IdTipoTransaccion INT            NULL,
    IdMoneda          INT            NULL,
    FechaTransaccion  VARCHAR(30)    NULL,   -- en la fuente es texto (formatos mixtos)
    FechaRegistro     DATETIME2      NULL,
    Monto             DECIMAL(18,4)  NULL,
    Descripcion       VARCHAR(250)   NULL,
    NumeroReferencia  VARCHAR(50)    NULL,
    Estado            VARCHAR(10)    NULL,
    FechaCarga        DATETIME       NOT NULL DEFAULT GETDATE()
);
-- Desde 02_TipoCambio.csv (separador ';')
CREATE TABLE stg.TipoCambio (
    FechaTipoCambio DATE          NOT NULL,
    CodigoMoneda    CHAR(3)       NOT NULL,
    TipoCambioCRC   DECIMAL(18,4) NULL,
    Fuente          VARCHAR(100)  NULL,
    Referencia      VARCHAR(100)  NULL,
    FechaCarga      DATETIME      NOT NULL DEFAULT GETDATE(),
    CONSTRAINT PK_stg_TipoCambio PRIMARY KEY (FechaTipoCambio, CodigoMoneda)
);
-- Desde 03_Sucursales.xlsx
CREATE TABLE stg.Sucursal (
    IdSucursal     INT          NOT NULL PRIMARY KEY,
    CodigoSucursal VARCHAR(20)  NOT NULL,
    Nombre         VARCHAR(150) NULL,
    Provincia      VARCHAR(100) NULL,
    Canton         VARCHAR(100) NULL,
    Estado         VARCHAR(10)  NULL,
    FechaCarga     DATETIME     NOT NULL DEFAULT GETDATE()
);
GO
