-- 02. Bronze: copia cruda de las fuentes, por lote (todo acepta NULL)
USE BFN_Medallion;
GO

IF OBJECT_ID('bronze.Moneda') IS NULL
CREATE TABLE bronze.Moneda (
    BronzeId          INT IDENTITY PRIMARY KEY,
    LoteCargaId       INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    IdMoneda          INT,
    CodigoISO         NVARCHAR(3),
    Nombre            NVARCHAR(40),
    EsBase            BIT);

IF OBJECT_ID('bronze.TipoTransaccion') IS NULL
CREATE TABLE bronze.TipoTransaccion (
    BronzeId          INT IDENTITY PRIMARY KEY,
    LoteCargaId       INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    IdTipoTransaccion INT,
    Codigo            NVARCHAR(20),
    Nombre            NVARCHAR(50),
    RequiereDestino   BIT,
    NaturalezaOrigen  NVARCHAR(1),
    NaturalezaDestino NVARCHAR(1));

IF OBJECT_ID('bronze.Cliente') IS NULL
CREATE TABLE bronze.Cliente (
    BronzeId          INT IDENTITY PRIMARY KEY,
    LoteCargaId       INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    IdCliente         INT,
    Identificacion    NVARCHAR(20),
    Nombre            NVARCHAR(60),
    Apellido          NVARCHAR(60),
    Correo            NVARCHAR(120),
    Telefono          NVARCHAR(20),
    FechaNacimiento   DATE,
    FechaRegistro     DATETIME2(0),
    Estado            NVARCHAR(1));

IF OBJECT_ID('bronze.Cuenta') IS NULL
CREATE TABLE bronze.Cuenta (
    BronzeId          INT IDENTITY PRIMARY KEY,
    LoteCargaId       INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    IdCuenta          BIGINT,
    NumeroCuenta      NVARCHAR(24),
    IdCliente         INT,
    CodigoSucursal    NVARCHAR(10),
    IdMoneda          INT,
    TipoCuenta        NVARCHAR(20),
    FechaApertura     DATE,
    Estado            NVARCHAR(1));

IF OBJECT_ID('bronze.SaldoInicialCuenta') IS NULL
CREATE TABLE bronze.SaldoInicialCuenta (
    BronzeId          INT IDENTITY PRIMARY KEY,
    LoteCargaId       INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    IdSaldoInicial    BIGINT,
    IdCuenta          BIGINT,
    FechaSaldoInicial DATE,
    SaldoInicial      DECIMAL(18,2),
    IdMoneda          INT);

-- FechaTransaccion queda como texto, igual que en la fuente
IF OBJECT_ID('bronze.Transaccion') IS NULL
CREATE TABLE bronze.Transaccion (
    BronzeId          INT IDENTITY PRIMARY KEY,
    LoteCargaId       INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    IdRegistroOrigen  BIGINT INDEX IX_BronzeTransaccion_IdRegistro,
    IdTransaccion     BIGINT,
    IdCuentaOrigen    BIGINT,
    IdCuentaDestino   BIGINT,
    CodigoSucursal    NVARCHAR(10),
    IdTipoTransaccion INT,
    IdMoneda          INT,
    FechaTransaccion  NVARCHAR(30),
    FechaRegistro     DATETIME2(0),
    Monto             DECIMAL(18,2),
    Descripcion       NVARCHAR(200),
    NumeroReferencia  NVARCHAR(40),
    Estado            NVARCHAR(1));

-- Archivos: tabla de paso para el BULK INSERT (*Archivo) + historial en bronze. Todo texto.
IF OBJECT_ID('bronze.TipoCambioArchivo') IS NULL
CREATE TABLE bronze.TipoCambioArchivo (
    FechaTipoCambio   NVARCHAR(50),
    CodigoMoneda      NVARCHAR(50),
    TipoCambioCRC     NVARCHAR(50),
    Fuente            NVARCHAR(100),
    Referencia        NVARCHAR(100));

IF OBJECT_ID('bronze.TipoCambio') IS NULL
CREATE TABLE bronze.TipoCambio (
    BronzeId          INT IDENTITY PRIMARY KEY,
    LoteCargaId       INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    ArchivoOrigen     NVARCHAR(260) NOT NULL,
    FechaTipoCambio   NVARCHAR(50),
    CodigoMoneda      NVARCHAR(50),
    TipoCambioCRC     NVARCHAR(50),
    Fuente            NVARCHAR(100),
    Referencia        NVARCHAR(100),
    INDEX IX_BronzeTipoCambio (FechaTipoCambio, CodigoMoneda));

IF OBJECT_ID('bronze.SucursalArchivo') IS NULL
CREATE TABLE bronze.SucursalArchivo (
    IdSucursal        NVARCHAR(50),
    CodigoSucursal    NVARCHAR(50),
    Nombre            NVARCHAR(200),
    Provincia         NVARCHAR(100),
    Canton            NVARCHAR(100),
    Estado            NVARCHAR(50));

IF OBJECT_ID('bronze.Sucursal') IS NULL
CREATE TABLE bronze.Sucursal (
    BronzeId          INT IDENTITY PRIMARY KEY,
    LoteCargaId       INT NOT NULL REFERENCES etl.LoteCarga(LoteCargaId),
    FechaIngesta      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    ArchivoOrigen     NVARCHAR(260) NOT NULL,
    IdSucursal        NVARCHAR(50),
    CodigoSucursal    NVARCHAR(50),
    Nombre            NVARCHAR(200),
    Provincia         NVARCHAR(100),
    Canton            NVARCHAR(100),
    Estado            NVARCHAR(50));
GO
