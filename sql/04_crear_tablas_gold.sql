-- 04. Gold: modelo estrella. Dimensiones con llave sustituta (...Key) + llave de negocio (Id...).
USE BFN_Medallion;
GO

IF OBJECT_ID('gold.DimFecha') IS NULL
CREATE TABLE gold.DimFecha (
    FechaKey           INT PRIMARY KEY,   -- yyyymmdd
    Fecha              DATE NOT NULL UNIQUE,
    Anio               SMALLINT NOT NULL,
    Trimestre          TINYINT NOT NULL,
    Mes                TINYINT NOT NULL,
    NombreMes          NVARCHAR(15) NOT NULL,
    DiaMes             TINYINT NOT NULL,
    DiaSemana          TINYINT NOT NULL,  -- 1 lunes ... 7 domingo
    NombreDia          NVARCHAR(15) NOT NULL,
    AnioMes            CHAR(7) NOT NULL,
    EsFinDeMes         BIT NOT NULL);

IF OBJECT_ID('gold.DimMoneda') IS NULL
CREATE TABLE gold.DimMoneda (
    MonedaKey          INT IDENTITY PRIMARY KEY,
    IdMoneda           INT NOT NULL UNIQUE,
    CodigoISO          CHAR(3) NOT NULL UNIQUE,
    Nombre             NVARCHAR(40) NOT NULL,
    EsBase             BIT NOT NULL,
    LoteCargaId        INT NOT NULL);

IF OBJECT_ID('gold.DimTipoTransaccion') IS NULL
CREATE TABLE gold.DimTipoTransaccion (
    TipoTransaccionKey INT IDENTITY PRIMARY KEY,
    IdTipoTransaccion  INT NOT NULL UNIQUE,
    Codigo             NVARCHAR(20) NOT NULL,
    Nombre             NVARCHAR(50) NOT NULL,
    RequiereDestino    BIT NOT NULL,
    NaturalezaOrigen   CHAR(1) NOT NULL,
    NaturalezaDestino  CHAR(1) NULL,
    LoteCargaId        INT NOT NULL);

IF OBJECT_ID('gold.DimSucursal') IS NULL
CREATE TABLE gold.DimSucursal (
    SucursalKey        INT IDENTITY PRIMARY KEY,
    CodigoSucursal     NVARCHAR(10) NOT NULL UNIQUE,
    IdSucursal         INT NOT NULL,
    Nombre             NVARCHAR(100) NOT NULL,
    Provincia          NVARCHAR(50) NOT NULL,
    Canton             NVARCHAR(50) NOT NULL,
    Estado             CHAR(1) NOT NULL,
    LoteCargaId        INT NOT NULL);

IF OBJECT_ID('gold.DimCliente') IS NULL
CREATE TABLE gold.DimCliente (
    ClienteKey         INT IDENTITY PRIMARY KEY,
    IdCliente          INT NOT NULL UNIQUE,
    Identificacion     NVARCHAR(20) NOT NULL,
    Nombre             NVARCHAR(60) NOT NULL,
    Apellido           NVARCHAR(60) NOT NULL,
    NombreCompleto     NVARCHAR(121) NOT NULL,
    Correo             NVARCHAR(120) NOT NULL,
    Telefono           NVARCHAR(20) NOT NULL,
    FechaNacimiento    DATE NULL,
    FechaRegistro      DATETIME2(0) NOT NULL,
    Estado             CHAR(1) NOT NULL,
    EstadoDescripcion  NVARCHAR(20) NOT NULL,
    LoteCargaId        INT NOT NULL);

IF OBJECT_ID('gold.DimCuenta') IS NULL
CREATE TABLE gold.DimCuenta (
    CuentaKey          INT IDENTITY PRIMARY KEY,
    IdCuenta           BIGINT NOT NULL UNIQUE,
    NumeroCuenta       NVARCHAR(24) NOT NULL,
    TipoCuenta         NVARCHAR(20) NOT NULL,
    FechaApertura      DATE NOT NULL,
    Estado             CHAR(1) NOT NULL,
    EstadoDescripcion  NVARCHAR(20) NOT NULL,
    IdCliente          INT NOT NULL,
    CodigoSucursal     NVARCHAR(10) NOT NULL,
    CodigoMoneda       CHAR(3) NOT NULL,
    LoteCargaId        INT NOT NULL);

-- Saldo inicial de cada cuenta (base del primer mes)
IF OBJECT_ID('gold.DimSaldoCuenta') IS NULL
CREATE TABLE gold.DimSaldoCuenta (
    SaldoCuentaKey     INT IDENTITY PRIMARY KEY,
    CuentaKey          INT NOT NULL UNIQUE REFERENCES gold.DimCuenta(CuentaKey),
    MonedaKey          INT NOT NULL REFERENCES gold.DimMoneda(MonedaKey),
    IdSaldoInicial     BIGINT NOT NULL,
    IdCuenta           BIGINT NOT NULL,
    FechaSaldoInicial  DATE NOT NULL,
    SaldoInicial       DECIMAL(18,2) NOT NULL,
    LoteCargaId        INT NOT NULL);

-- Grano: un movimiento por cuenta. Transferencia = ORIGEN (D) + DESTINO (C)
IF OBJECT_ID('gold.FactTransaccion') IS NULL
CREATE TABLE gold.FactTransaccion (
    MovimientoKey        BIGINT IDENTITY PRIMARY KEY,
    IdTransaccion        BIGINT NOT NULL,
    IdRegistroOrigen     BIGINT NOT NULL,
    TipoMovimiento       VARCHAR(7) NOT NULL,
    FechaKey             INT NOT NULL REFERENCES gold.DimFecha(FechaKey),
    CuentaKey            INT NOT NULL REFERENCES gold.DimCuenta(CuentaKey),
    ClienteKey           INT NOT NULL REFERENCES gold.DimCliente(ClienteKey),
    SucursalKey          INT NOT NULL REFERENCES gold.DimSucursal(SucursalKey),
    TipoTransaccionKey   INT NOT NULL REFERENCES gold.DimTipoTransaccion(TipoTransaccionKey),
    MonedaKey            INT NOT NULL REFERENCES gold.DimMoneda(MonedaKey),
    FechaHoraTransaccion DATETIME2(0) NOT NULL,
    Naturaleza           CHAR(1) NOT NULL,
    Estado               CHAR(1) NOT NULL,
    MontoOriginal        DECIMAL(18,2) NOT NULL,
    TipoCambioCRC        DECIMAL(18,4) NOT NULL,
    MontoCRC             DECIMAL(18,2) NOT NULL,
    MontoNeto            DECIMAL(18,2) NOT NULL,   -- con signo
    MontoNetoCRC         DECIMAL(18,2) NOT NULL,   -- con signo
    NumeroReferencia     NVARCHAR(40) NULL,
    Descripcion          NVARCHAR(200) NULL,
    LoteCargaId          INT NOT NULL INDEX IX_FactTransaccion_Lote,
    UNIQUE (IdTransaccion, TipoMovimiento));

-- Grano: una cuenta por mes (FechaCierreKey = último día del mes). Montos en la moneda de la cuenta.
IF OBJECT_ID('gold.FactSaldoCuenta') IS NULL
CREATE TABLE gold.FactSaldoCuenta (
    SaldoKey             BIGINT IDENTITY PRIMARY KEY,
    FechaCierreKey       INT NOT NULL REFERENCES gold.DimFecha(FechaKey),
    CuentaKey            INT NOT NULL REFERENCES gold.DimCuenta(CuentaKey),
    ClienteKey           INT NOT NULL REFERENCES gold.DimCliente(ClienteKey),
    SucursalKey          INT NOT NULL REFERENCES gold.DimSucursal(SucursalKey),
    MonedaKey            INT NOT NULL REFERENCES gold.DimMoneda(MonedaKey),
    SaldoInicial         DECIMAL(18,2) NOT NULL,
    TotalCreditos        DECIMAL(18,2) NOT NULL,
    TotalDebitos         DECIMAL(18,2) NOT NULL,
    SaldoFinal           DECIMAL(18,2) NOT NULL,
    CantidadMovimientos  INT NOT NULL,
    TipoCambioCierre     DECIMAL(18,4) NOT NULL,
    SaldoInicialCRC      DECIMAL(18,2) NOT NULL,
    SaldoFinalCRC        DECIMAL(18,2) NOT NULL,
    LoteCargaId          INT NOT NULL,
    UNIQUE (CuentaKey, FechaCierreKey));
GO
