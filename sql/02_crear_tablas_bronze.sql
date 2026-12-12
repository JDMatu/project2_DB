/* =====================================================================
   02 - Capa BRONZE
   ===================================================================== */
USE BFN_Medallion;
GO

/* ---------- Tablas que vienen de BFN_Operacional (SQL Server) ---------- */

IF OBJECT_ID('bronze.Moneda', 'U') IS NULL
CREATE TABLE bronze.Moneda (
    BronzeId      INT IDENTITY(1,1) PRIMARY KEY,
    LoteCargaId   INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta  DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    IdMoneda      INT NULL,
    CodigoISO     NVARCHAR(3) NULL,
    Nombre        NVARCHAR(40) NULL,
    EsBase        BIT NULL
);
GO

IF OBJECT_ID('bronze.TipoTransaccion', 'U') IS NULL
CREATE TABLE bronze.TipoTransaccion (
    BronzeId           INT IDENTITY(1,1) PRIMARY KEY,
    LoteCargaId        INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta       DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    IdTipoTransaccion  INT NULL,
    Codigo             NVARCHAR(20) NULL,
    Nombre             NVARCHAR(50) NULL,
    RequiereDestino    BIT NULL,
    NaturalezaOrigen   NVARCHAR(1) NULL,
    NaturalezaDestino  NVARCHAR(1) NULL
);
GO

IF OBJECT_ID('bronze.Cliente', 'U') IS NULL
CREATE TABLE bronze.Cliente (
    BronzeId         INT IDENTITY(1,1) PRIMARY KEY,
    LoteCargaId      INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta     DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    IdCliente        INT NULL,
    Identificacion   NVARCHAR(20) NULL,
    Nombre           NVARCHAR(60) NULL,
    Apellido         NVARCHAR(60) NULL,
    Correo           NVARCHAR(120) NULL,
    Telefono         NVARCHAR(20) NULL,
    FechaNacimiento  DATE NULL,
    FechaRegistro    DATETIME2(0) NULL,
    Estado           NVARCHAR(1) NULL
);
GO

IF OBJECT_ID('bronze.Cuenta', 'U') IS NULL
CREATE TABLE bronze.Cuenta (
    BronzeId        INT IDENTITY(1,1) PRIMARY KEY,
    LoteCargaId     INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta    DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    IdCuenta        BIGINT NULL,
    NumeroCuenta    NVARCHAR(24) NULL,
    IdCliente       INT NULL,
    CodigoSucursal  NVARCHAR(10) NULL,
    IdMoneda        INT NULL,
    TipoCuenta      NVARCHAR(20) NULL,
    FechaApertura   DATE NULL,
    Estado          NVARCHAR(1) NULL
);
GO

IF OBJECT_ID('bronze.SaldoInicialCuenta', 'U') IS NULL
CREATE TABLE bronze.SaldoInicialCuenta (
    BronzeId           INT IDENTITY(1,1) PRIMARY KEY,
    LoteCargaId        INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta       DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    IdSaldoInicial     BIGINT NULL,
    IdCuenta           BIGINT NULL,
    FechaSaldoInicial  DATE NULL,
    SaldoInicial       DECIMAL(18,2) NULL,
    IdMoneda           INT NULL
);
GO

IF OBJECT_ID('bronze.Transaccion', 'U') IS NULL
CREATE TABLE bronze.Transaccion (
    BronzeId           INT IDENTITY(1,1) PRIMARY KEY,
    LoteCargaId        INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta       DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    IdRegistroOrigen   BIGINT NULL,
    IdTransaccion      BIGINT NULL,
    IdCuentaOrigen     BIGINT NULL,
    IdCuentaDestino    BIGINT NULL,
    CodigoSucursal     NVARCHAR(10) NULL,
    IdTipoTransaccion  INT NULL,
    IdMoneda           INT NULL,
    FechaTransaccion   NVARCHAR(30) NULL,
    FechaRegistro      DATETIME2(0) NULL,
    Monto              DECIMAL(18,2) NULL,
    Descripcion        NVARCHAR(200) NULL,
    NumeroReferencia   NVARCHAR(40) NULL,
    Estado             NVARCHAR(1) NULL
);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_BronzeTransaccion_IdRegistroOrigen')
    CREATE INDEX IX_BronzeTransaccion_IdRegistroOrigen ON bronze.Transaccion (IdRegistroOrigen);
GO

/* ---------- Archivos (CSV de tipo de cambio y Excel de sucursales) ----------
   Cada archivo tiene dos tablas:
     *Archivo -> tabla de paso donde cae el BULK INSERT (se vacía en cada carga)
     la otra  -> historial en bronze con lote, archivo y fecha de ingesta
   Todo como texto: la conversión de tipos se hace en silver. */

IF OBJECT_ID('bronze.TipoCambioArchivo', 'U') IS NULL
CREATE TABLE bronze.TipoCambioArchivo (
    FechaTipoCambio  NVARCHAR(50) NULL,
    CodigoMoneda     NVARCHAR(50) NULL,
    TipoCambioCRC    NVARCHAR(50) NULL,
    Fuente           NVARCHAR(100) NULL,
    Referencia       NVARCHAR(100) NULL
);
GO

IF OBJECT_ID('bronze.TipoCambio', 'U') IS NULL
CREATE TABLE bronze.TipoCambio (
    BronzeId         INT IDENTITY(1,1) PRIMARY KEY,
    LoteCargaId      INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta     DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    ArchivoOrigen    NVARCHAR(260) NOT NULL,
    FechaTipoCambio  NVARCHAR(50) NULL,
    CodigoMoneda     NVARCHAR(50) NULL,
    TipoCambioCRC    NVARCHAR(50) NULL,
    Fuente           NVARCHAR(100) NULL,
    Referencia       NVARCHAR(100) NULL
);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_BronzeTipoCambio_Fecha_Moneda')
    CREATE INDEX IX_BronzeTipoCambio_Fecha_Moneda ON bronze.TipoCambio (FechaTipoCambio, CodigoMoneda);
GO

IF OBJECT_ID('bronze.SucursalArchivo', 'U') IS NULL
CREATE TABLE bronze.SucursalArchivo (
    IdSucursal      NVARCHAR(50) NULL,
    CodigoSucursal  NVARCHAR(50) NULL,
    Nombre          NVARCHAR(200) NULL,
    Provincia       NVARCHAR(100) NULL,
    Canton          NVARCHAR(100) NULL,
    Estado          NVARCHAR(50) NULL
);
GO

IF OBJECT_ID('bronze.Sucursal', 'U') IS NULL
CREATE TABLE bronze.Sucursal (
    BronzeId        INT IDENTITY(1,1) PRIMARY KEY,
    LoteCargaId     INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta    DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    ArchivoOrigen   NVARCHAR(260) NOT NULL,
    IdSucursal      NVARCHAR(50) NULL,
    CodigoSucursal  NVARCHAR(50) NULL,
    Nombre          NVARCHAR(200) NULL,
    Provincia       NVARCHAR(100) NULL,
    Canton          NVARCHAR(100) NULL,
    Estado          NVARCHAR(50) NULL
);
GO

SELECT TABLE_SCHEMA AS Esquema, TABLE_NAME AS Tabla
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'bronze'
ORDER BY TABLE_NAME;
GO
