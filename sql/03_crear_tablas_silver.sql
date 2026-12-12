-- 03. Silver: datos limpios y validados, una fila por clave de negocio.
-- LoteCargaId = último lote que insertó o cambió la fila.
USE BFN_Medallion;
GO

IF OBJECT_ID('silver.Moneda') IS NULL
CREATE TABLE silver.Moneda (
    IdMoneda          INT PRIMARY KEY,
    CodigoISO         CHAR(3) NOT NULL,
    Nombre            NVARCHAR(40) NOT NULL,
    EsBase            BIT NOT NULL,
    LoteCargaId       INT NOT NULL);

IF OBJECT_ID('silver.TipoTransaccion') IS NULL
CREATE TABLE silver.TipoTransaccion (
    IdTipoTransaccion INT PRIMARY KEY,
    Codigo            NVARCHAR(20) NOT NULL,
    Nombre            NVARCHAR(50) NOT NULL,
    RequiereDestino   BIT NOT NULL,
    NaturalezaOrigen  CHAR(1) NOT NULL,   -- C suma, D resta
    NaturalezaDestino CHAR(1) NULL,
    LoteCargaId       INT NOT NULL);

IF OBJECT_ID('silver.Sucursal') IS NULL
CREATE TABLE silver.Sucursal (
    CodigoSucursal    NVARCHAR(10) PRIMARY KEY,
    IdSucursal        INT NOT NULL,
    Nombre            NVARCHAR(100) NOT NULL,
    Provincia         NVARCHAR(50) NOT NULL,
    Canton            NVARCHAR(50) NOT NULL,
    Estado            CHAR(1) NOT NULL,
    LoteCargaId       INT NOT NULL);

IF OBJECT_ID('silver.Cliente') IS NULL
CREATE TABLE silver.Cliente (
    IdCliente         INT PRIMARY KEY,
    Identificacion    NVARCHAR(20) NOT NULL,
    Nombre            NVARCHAR(60) NOT NULL,
    Apellido          NVARCHAR(60) NOT NULL,
    Correo            NVARCHAR(120) NOT NULL,
    Telefono          NVARCHAR(20) NOT NULL,
    FechaNacimiento   DATE NULL,
    FechaRegistro     DATETIME2(0) NOT NULL,
    Estado            CHAR(1) NOT NULL,
    LoteCargaId       INT NOT NULL);

IF OBJECT_ID('silver.Cuenta') IS NULL
CREATE TABLE silver.Cuenta (
    IdCuenta          BIGINT PRIMARY KEY,
    NumeroCuenta      NVARCHAR(24) NOT NULL,
    IdCliente         INT NOT NULL,
    CodigoSucursal    NVARCHAR(10) NOT NULL,
    IdMoneda          INT NOT NULL,
    TipoCuenta        NVARCHAR(20) NOT NULL,
    FechaApertura     DATE NOT NULL,
    Estado            CHAR(1) NOT NULL,
    LoteCargaId       INT NOT NULL);

-- Un saldo inicial por cuenta: punto de partida de los saldos mensuales
IF OBJECT_ID('silver.SaldoInicialCuenta') IS NULL
CREATE TABLE silver.SaldoInicialCuenta (
    IdCuenta          BIGINT PRIMARY KEY,
    IdSaldoInicial    BIGINT NOT NULL,
    FechaSaldoInicial DATE NOT NULL,
    SaldoInicial      DECIMAL(18,2) NOT NULL,
    IdMoneda          INT NOT NULL,
    LoteCargaId       INT NOT NULL);

IF OBJECT_ID('silver.TipoCambio') IS NULL
CREATE TABLE silver.TipoCambio (
    Fecha             DATE NOT NULL,
    CodigoMoneda      CHAR(3) NOT NULL,
    TipoCambioCRC     DECIMAL(18,4) NOT NULL,
    Fuente            NVARCHAR(100) NULL,
    Referencia        NVARCHAR(100) NULL,
    LoteCargaId       INT NOT NULL,
    PRIMARY KEY (Fecha, CodigoMoneda));

IF OBJECT_ID('silver.Transaccion') IS NULL
CREATE TABLE silver.Transaccion (
    IdTransaccion     BIGINT PRIMARY KEY,
    IdRegistroOrigen  BIGINT NOT NULL UNIQUE,
    IdCuentaOrigen    BIGINT NOT NULL,
    IdCuentaDestino   BIGINT NULL,
    CodigoSucursal    NVARCHAR(10) NOT NULL,
    IdTipoTransaccion INT NOT NULL,
    IdMoneda          INT NOT NULL,
    FechaTransaccion  DATETIME2(0) NOT NULL,
    FechaRegistro     DATETIME2(0) NOT NULL,
    Monto             DECIMAL(18,2) NOT NULL,
    Descripcion       NVARCHAR(200) NULL,
    NumeroReferencia  NVARCHAR(40) NULL,
    Estado            CHAR(1) NOT NULL,   -- A aprobada, P pendiente
    LoteCargaId       INT NOT NULL INDEX IX_SilverTransaccion_Lote);
GO
