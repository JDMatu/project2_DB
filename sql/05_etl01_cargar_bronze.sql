-- 05. ETL 01: fuentes -> bronze.
-- Maestras: foto completa. Transacciones: marca de agua. Tipo de cambio: solo fecha + moneda nuevas.
USE BFN_Medallion;
SET NOCOUNT ON;

DECLARE @Carpeta           NVARCHAR(260) = N'C:\BFN\data\',
        @ArchivoTipoCambio NVARCHAR(100) = N'02_TipoCambio.csv',   -- prueba incremental: 02_TipoCambio_actualizado.csv
        @ArchivoSucursales NVARCHAR(100) = N'03_Sucursales.csv',
        @Lote              INT,
        @MarcaAgua         BIGINT,
        @sql               NVARCHAR(MAX);

INSERT INTO etl.LoteCarga DEFAULT VALUES;
SET @Lote = SCOPE_IDENTITY();

-- 1) Maestras
INSERT INTO bronze.Moneda (
    LoteCargaId, IdMoneda, CodigoISO, Nombre, EsBase)
SELECT
    @Lote, IdMoneda, CodigoISO, Nombre, EsBase
FROM BFN_Operacional.dbo.Moneda;

INSERT INTO bronze.TipoTransaccion (
    LoteCargaId, IdTipoTransaccion, Codigo, Nombre,
    RequiereDestino, NaturalezaOrigen, NaturalezaDestino)
SELECT
    @Lote, IdTipoTransaccion, Codigo, Nombre,
    RequiereDestino, NaturalezaOrigen, NaturalezaDestino
FROM BFN_Operacional.dbo.TipoTransaccion;

INSERT INTO bronze.Cliente (
    LoteCargaId, IdCliente, Identificacion, Nombre, Apellido,
    Correo, Telefono, FechaNacimiento, FechaRegistro, Estado)
SELECT
    @Lote, IdCliente, Identificacion, Nombre, Apellido,
    Correo, Telefono, FechaNacimiento, FechaRegistro, Estado
FROM BFN_Operacional.dbo.Cliente;

INSERT INTO bronze.Cuenta (
    LoteCargaId, IdCuenta, NumeroCuenta, IdCliente, CodigoSucursal,
    IdMoneda, TipoCuenta, FechaApertura, Estado)
SELECT
    @Lote, IdCuenta, NumeroCuenta, IdCliente, CodigoSucursal,
    IdMoneda, TipoCuenta, FechaApertura, Estado
FROM BFN_Operacional.dbo.Cuenta;

INSERT INTO bronze.SaldoInicialCuenta (
    LoteCargaId, IdSaldoInicial, IdCuenta, FechaSaldoInicial, SaldoInicial, IdMoneda)
SELECT
    @Lote, IdSaldoInicial, IdCuenta, FechaSaldoInicial, SaldoInicial, IdMoneda
FROM BFN_Operacional.dbo.SaldoInicialCuenta;

-- 2) Transacciones: solo IdRegistroOrigen (IDENTITY) mayor al último ya extraído
SELECT @MarcaAgua = ISNULL(MAX(IdRegistroOrigen), 0)
FROM bronze.Transaccion;

INSERT INTO bronze.Transaccion (
    LoteCargaId, IdRegistroOrigen, IdTransaccion, IdCuentaOrigen, IdCuentaDestino,
    CodigoSucursal, IdTipoTransaccion, IdMoneda, FechaTransaccion, FechaRegistro,
    Monto, Descripcion, NumeroReferencia, Estado)
SELECT
    @Lote, IdRegistroOrigen, IdTransaccion, IdCuentaOrigen, IdCuentaDestino,
    CodigoSucursal, IdTipoTransaccion, IdMoneda, FechaTransaccion, FechaRegistro,
    Monto, Descripcion, NumeroReferencia, Estado
FROM BFN_Operacional.dbo.Transaccion
WHERE IdRegistroOrigen > @MarcaAgua;

-- 3) Tipo de cambio (CSV con ;)
TRUNCATE TABLE bronze.TipoCambioArchivo;

SET @sql = N'BULK INSERT bronze.TipoCambioArchivo
    FROM ''' + @Carpeta + @ArchivoTipoCambio + N'''
    WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDTERMINATOR = '';'',
          ROWTERMINATOR = ''0x0a'', CODEPAGE = ''65001'');';
EXEC sp_executesql @sql;

INSERT INTO bronze.TipoCambio (
    LoteCargaId, ArchivoOrigen, FechaTipoCambio, CodigoMoneda,
    TipoCambioCRC, Fuente, Referencia)
SELECT
    @Lote, @ArchivoTipoCambio, a.FechaTipoCambio, a.CodigoMoneda,
    a.TipoCambioCRC, a.Fuente, a.Referencia
FROM bronze.TipoCambioArchivo a
WHERE NOT EXISTS (
    SELECT 1
    FROM bronze.TipoCambio b
    WHERE b.FechaTipoCambio = a.FechaTipoCambio
      AND b.CodigoMoneda = a.CodigoMoneda);

-- 4) Sucursales (Excel guardado como CSV con ;)
TRUNCATE TABLE bronze.SucursalArchivo;

SET @sql = N'BULK INSERT bronze.SucursalArchivo
    FROM ''' + @Carpeta + @ArchivoSucursales + N'''
    WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDTERMINATOR = '';'',
          ROWTERMINATOR = ''0x0a'', CODEPAGE = ''65001'');';
EXEC sp_executesql @sql;

INSERT INTO bronze.Sucursal (
    LoteCargaId, ArchivoOrigen, IdSucursal, CodigoSucursal,
    Nombre, Provincia, Canton, Estado)
SELECT
    @Lote, @ArchivoSucursales, IdSucursal, CodigoSucursal,
    Nombre, Provincia, Canton, Estado
FROM bronze.SucursalArchivo;

-- Resultado
SELECT
    @Lote                                                              AS Lote,
    @MarcaAgua                                                         AS MarcaAguaAnterior,
    (SELECT MAX(IdRegistroOrigen) FROM bronze.Transaccion)             AS MarcaAguaNueva,
    (SELECT COUNT(*) FROM bronze.Transaccion WHERE LoteCargaId = @Lote) AS TransaccionesNuevas,
    (SELECT COUNT(*) FROM bronze.TipoCambio  WHERE LoteCargaId = @Lote) AS TipoCambioNuevos,
    (SELECT COUNT(*) FROM bronze.Cliente     WHERE LoteCargaId = @Lote) AS Clientes,
    (SELECT COUNT(*) FROM bronze.Cuenta      WHERE LoteCargaId = @Lote) AS Cuentas,
    (SELECT COUNT(*) FROM bronze.Sucursal    WHERE LoteCargaId = @Lote) AS Sucursales;
