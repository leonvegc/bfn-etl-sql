/* BFN_DW: modelo estrella. Llaves sustitutas IDENTITY; llave de negocio con UNIQUE
   para que la carga incremental (MERGE / NOT EXISTS) no duplique. Moneda base: CRC. */
IF DB_ID('BFN_DW') IS NULL CREATE DATABASE BFN_DW;
GO
USE BFN_DW;
GO
CREATE TABLE dbo.DimFecha (
    FechaKey   INT         NOT NULL PRIMARY KEY,   -- yyyymmdd
    Fecha      DATE        NOT NULL UNIQUE,
    Anio       SMALLINT    NOT NULL,
    Trimestre  TINYINT     NOT NULL,
    Mes        TINYINT     NOT NULL,
    NombreMes  VARCHAR(20) NOT NULL,
    Dia        TINYINT     NOT NULL,
    DiaSemana  VARCHAR(20) NOT NULL,
    EsFinMes   BIT         NOT NULL
);
CREATE TABLE dbo.DimMoneda (
    MonedaKey  INT IDENTITY PRIMARY KEY,
    IdMoneda   INT          NOT NULL UNIQUE,
    CodigoISO  CHAR(3)      NOT NULL,
    Nombre     VARCHAR(100) NULL,
    EsBase     BIT          NULL
);
CREATE TABLE dbo.DimTipoTransaccion (
    TipoTransaccionKey INT IDENTITY PRIMARY KEY,
    IdTipoTransaccion  INT          NOT NULL UNIQUE,
    Codigo             VARCHAR(30)  NOT NULL,
    Nombre             VARCHAR(100) NULL,
    RequiereDestino    BIT          NULL,
    NaturalezaOrigen   VARCHAR(10)  NULL,
    NaturalezaDestino  VARCHAR(10)  NULL
);
CREATE TABLE dbo.DimSucursal (
    SucursalKey    INT IDENTITY PRIMARY KEY,
    CodigoSucursal VARCHAR(20)  NOT NULL UNIQUE,
    IdSucursal     INT          NULL,          -- NULL si el código solo existe en la BD
    Nombre         VARCHAR(150) NULL,
    Provincia      VARCHAR(100) NULL,
    Canton         VARCHAR(100) NULL,
    Estado         VARCHAR(10)  NULL
);
CREATE TABLE dbo.DimCliente (
    ClienteKey      INT IDENTITY PRIMARY KEY,
    IdCliente       INT          NOT NULL UNIQUE,
    Identificacion  VARCHAR(50)  NULL,
    NombreCompleto  VARCHAR(200) NULL,
    Correo          VARCHAR(150) NULL,
    Telefono        VARCHAR(50)  NULL,
    FechaNacimiento DATE         NULL,
    Estado          VARCHAR(10)  NULL
);
CREATE TABLE dbo.DimCuenta (
    CuentaKey     INT IDENTITY PRIMARY KEY,
    IdCuenta      BIGINT       NOT NULL UNIQUE,
    NumeroCuenta  VARCHAR(50)  NULL,
    TipoCuenta    VARCHAR(50)  NULL,
    FechaApertura DATE         NULL,
    Estado        VARCHAR(10)  NULL,
    ClienteKey    INT NULL REFERENCES dbo.DimCliente(ClienteKey),
    SucursalKey   INT NULL REFERENCES dbo.DimSucursal(SucursalKey),
    MonedaKey     INT NULL REFERENCES dbo.DimMoneda(MonedaKey)
);
GO
/* Hecho 1: una fila por transacción (todas, cualquier estado). */
CREATE TABLE dbo.FactTransacciones (
    TransaccionKey     BIGINT IDENTITY PRIMARY KEY,
    IdRegistroOrigen   BIGINT        NOT NULL UNIQUE,   -- llave para incremental (PK en la fuente)
    IdTransaccion      BIGINT        NULL,
    NumeroReferencia   VARCHAR(50)   NULL,
    FechaKey           INT           NOT NULL REFERENCES dbo.DimFecha(FechaKey),
    TipoTransaccionKey INT           NOT NULL REFERENCES dbo.DimTipoTransaccion(TipoTransaccionKey),
    CuentaOrigenKey    INT           NULL REFERENCES dbo.DimCuenta(CuentaKey),
    CuentaDestinoKey   INT           NULL REFERENCES dbo.DimCuenta(CuentaKey),
    ClienteKey         INT           NULL REFERENCES dbo.DimCliente(ClienteKey),
    SucursalKey        INT           NULL REFERENCES dbo.DimSucursal(SucursalKey),
    MonedaKey          INT           NOT NULL REFERENCES dbo.DimMoneda(MonedaKey),
    Estado             VARCHAR(10)   NULL,
    Monto              DECIMAL(18,4) NOT NULL,          -- moneda original
    TipoCambioCRC      DECIMAL(18,4) NULL,              -- 1 si es CRC
    MontoCRC           DECIMAL(18,4) NULL,
    FechaCarga         DATETIME      NOT NULL DEFAULT GETDATE()
);
GO
/* Hecho 2: saldo por cuenta y mes. Solo Estado='A'; transferencias = débito origen + crédito destino.
   SaldoInicial del 1er mes = stg.SaldoInicial; siguientes = SaldoFinal del mes anterior.
   SaldoFinalCRC con el tipo de cambio de cierre (último día del mes). */
CREATE TABLE dbo.FactSaldosCuenta (
    CuentaKey         INT           NOT NULL REFERENCES dbo.DimCuenta(CuentaKey),
    PeriodoKey        INT           NOT NULL REFERENCES dbo.DimFecha(FechaKey),  -- último día del mes
    MonedaKey         INT           NOT NULL REFERENCES dbo.DimMoneda(MonedaKey),
    SaldoInicial      DECIMAL(18,4) NOT NULL,
    TotalCreditos     DECIMAL(18,4) NOT NULL,
    TotalDebitos      DECIMAL(18,4) NOT NULL,
    SaldoFinal        DECIMAL(18,4) NOT NULL,
    TipoCambioCierre  DECIMAL(18,4) NULL,
    SaldoInicialCRC   DECIMAL(18,4) NULL,
    SaldoFinalCRC     DECIMAL(18,4) NULL,
    CantidadMovimientos INT         NOT NULL,
    FechaCarga        DATETIME      NOT NULL DEFAULT GETDATE(),
    CONSTRAINT PK_FactSaldosCuenta PRIMARY KEY (CuentaKey, PeriodoKey)
);
GO
