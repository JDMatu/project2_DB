-- 07. ETL 02: silver -> gold, dimensiones (antes que los hechos).
-- Solo filas de silver nuevas o cambiadas en los lotes en estado SILVER; se insertan o se sobrescriben.
USE BFN_Medallion;
SET NOCOUNT ON;

DROP TABLE IF EXISTS #Lotes, #Cambios;

SELECT LoteCargaId
INTO #Lotes
FROM etl.LoteCarga
WHERE Estado = 'SILVER';

IF NOT EXISTS (SELECT 1 FROM #Lotes)
BEGIN
    PRINT 'No hay lotes en SILVER.';
    RETURN;
END

CREATE TABLE #Cambios (
    Tabla  NVARCHAR(30) COLLATE DATABASE_DEFAULT,
    Accion NVARCHAR(10) COLLATE DATABASE_DEFAULT);

/* ============================== 1) DimFecha ============================== */
-- Años completos que cubren las fechas de los datos
DECLARE @Desde DATE, @Hasta DATE;

SELECT
    @Desde = DATEFROMPARTS(YEAR(MIN(Fecha)), 1, 1),
    @Hasta = DATEFROMPARTS(YEAR(MAX(Fecha)), 12, 31)
FROM (
    SELECT FechaSaldoInicial AS Fecha FROM silver.SaldoInicialCuenta
    UNION ALL
    SELECT CAST(FechaTransaccion AS DATE) FROM silver.Transaccion
    UNION ALL
    SELECT Fecha FROM silver.TipoCambio) f;

INSERT INTO gold.DimFecha (
    FechaKey, Fecha, Anio, Trimestre, Mes, NombreMes,
    DiaMes, DiaSemana, NombreDia, AnioMes, EsFinDeMes)
OUTPUT 'DimFecha', 'INSERT' INTO #Cambios
SELECT
    CONVERT(INT, CONVERT(CHAR(8), f.Fecha, 112)),
    f.Fecha,
    YEAR(f.Fecha),
    DATEPART(QUARTER, f.Fecha),
    MONTH(f.Fecha),
    CHOOSE(MONTH(f.Fecha), N'Enero', N'Febrero', N'Marzo', N'Abril', N'Mayo', N'Junio', N'Julio',
           N'Agosto', N'Septiembre', N'Octubre', N'Noviembre', N'Diciembre'),
    DAY(f.Fecha),
    DATEDIFF(DAY, '19000101', f.Fecha) % 7 + 1,     -- 1900-01-01 fue lunes
    CHOOSE(DATEDIFF(DAY, '19000101', f.Fecha) % 7 + 1, N'Lunes', N'Martes', N'Miércoles',
           N'Jueves', N'Viernes', N'Sábado', N'Domingo'),
    CONVERT(CHAR(7), f.Fecha, 120),
    IIF(f.Fecha = EOMONTH(f.Fecha), 1, 0)
FROM (
    SELECT DATEADD(DAY, value, @Desde) AS Fecha
    FROM GENERATE_SERIES(0, DATEDIFF(DAY, @Desde, @Hasta))) f
WHERE NOT EXISTS (SELECT 1 FROM gold.DimFecha d WHERE d.Fecha = f.Fecha);

/* ============================== 2) DimMoneda ============================== */
MERGE gold.DimMoneda t
USING (
    SELECT *
    FROM silver.Moneda
    WHERE LoteCargaId IN (SELECT LoteCargaId FROM #Lotes)) s
    ON t.IdMoneda = s.IdMoneda
WHEN MATCHED THEN UPDATE SET
    CodigoISO   = s.CodigoISO,
    Nombre      = s.Nombre,
    EsBase      = s.EsBase,
    LoteCargaId = s.LoteCargaId
WHEN NOT MATCHED THEN
    INSERT (IdMoneda, CodigoISO, Nombre, EsBase, LoteCargaId)
    VALUES (s.IdMoneda, s.CodigoISO, s.Nombre, s.EsBase, s.LoteCargaId)
OUTPUT 'DimMoneda', $action INTO #Cambios;

/* ========================== 3) DimTipoTransaccion ========================== */
MERGE gold.DimTipoTransaccion t
USING (
    SELECT *
    FROM silver.TipoTransaccion
    WHERE LoteCargaId IN (SELECT LoteCargaId FROM #Lotes)) s
    ON t.IdTipoTransaccion = s.IdTipoTransaccion
WHEN MATCHED THEN UPDATE SET
    Codigo            = s.Codigo,
    Nombre            = s.Nombre,
    RequiereDestino   = s.RequiereDestino,
    NaturalezaOrigen  = s.NaturalezaOrigen,
    NaturalezaDestino = s.NaturalezaDestino,
    LoteCargaId       = s.LoteCargaId
WHEN NOT MATCHED THEN
    INSERT (IdTipoTransaccion, Codigo, Nombre, RequiereDestino,
            NaturalezaOrigen, NaturalezaDestino, LoteCargaId)
    VALUES (s.IdTipoTransaccion, s.Codigo, s.Nombre, s.RequiereDestino,
            s.NaturalezaOrigen, s.NaturalezaDestino, s.LoteCargaId)
OUTPUT 'DimTipoTransaccion', $action INTO #Cambios;

/* ============================= 4) DimSucursal ============================= */
MERGE gold.DimSucursal t
USING (
    SELECT *
    FROM silver.Sucursal
    WHERE LoteCargaId IN (SELECT LoteCargaId FROM #Lotes)) s
    ON t.CodigoSucursal = s.CodigoSucursal
WHEN MATCHED THEN UPDATE SET
    IdSucursal  = s.IdSucursal,
    Nombre      = s.Nombre,
    Provincia   = s.Provincia,
    Canton      = s.Canton,
    Estado      = s.Estado,
    LoteCargaId = s.LoteCargaId
WHEN NOT MATCHED THEN
    INSERT (CodigoSucursal, IdSucursal, Nombre, Provincia, Canton, Estado, LoteCargaId)
    VALUES (s.CodigoSucursal, s.IdSucursal, s.Nombre, s.Provincia, s.Canton, s.Estado, s.LoteCargaId)
OUTPUT 'DimSucursal', $action INTO #Cambios;

/* ============================== 5) DimCliente ============================== */
MERGE gold.DimCliente t
USING (
    SELECT
        *,
        CONCAT(Nombre, N' ', Apellido)              AS NombreCompleto,
        IIF(Estado = 'A', N'Activo', N'Inactivo')   AS EstadoDescripcion
    FROM silver.Cliente
    WHERE LoteCargaId IN (SELECT LoteCargaId FROM #Lotes)) s
    ON t.IdCliente = s.IdCliente
WHEN MATCHED THEN UPDATE SET
    Identificacion    = s.Identificacion,
    Nombre            = s.Nombre,
    Apellido          = s.Apellido,
    NombreCompleto    = s.NombreCompleto,
    Correo            = s.Correo,
    Telefono          = s.Telefono,
    FechaNacimiento   = s.FechaNacimiento,
    FechaRegistro     = s.FechaRegistro,
    Estado            = s.Estado,
    EstadoDescripcion = s.EstadoDescripcion,
    LoteCargaId       = s.LoteCargaId
WHEN NOT MATCHED THEN
    INSERT (IdCliente, Identificacion, Nombre, Apellido, NombreCompleto, Correo,
            Telefono, FechaNacimiento, FechaRegistro, Estado, EstadoDescripcion, LoteCargaId)
    VALUES (s.IdCliente, s.Identificacion, s.Nombre, s.Apellido, s.NombreCompleto, s.Correo,
            s.Telefono, s.FechaNacimiento, s.FechaRegistro, s.Estado, s.EstadoDescripcion, s.LoteCargaId)
OUTPUT 'DimCliente', $action INTO #Cambios;

/* ============================== 6) DimCuenta ============================== */
MERGE gold.DimCuenta t
USING (
    SELECT
        c.*,
        m.CodigoISO AS CodigoMoneda,
        CASE c.Estado WHEN 'A' THEN N'Activa'
                      WHEN 'I' THEN N'Inactiva'
                      ELSE N'Cerrada' END AS EstadoDescripcion
    FROM silver.Cuenta c
    JOIN silver.Moneda m ON m.IdMoneda = c.IdMoneda
    WHERE c.LoteCargaId IN (SELECT LoteCargaId FROM #Lotes)) s
    ON t.IdCuenta = s.IdCuenta
WHEN MATCHED THEN UPDATE SET
    NumeroCuenta      = s.NumeroCuenta,
    TipoCuenta        = s.TipoCuenta,
    FechaApertura     = s.FechaApertura,
    Estado            = s.Estado,
    EstadoDescripcion = s.EstadoDescripcion,
    IdCliente         = s.IdCliente,
    CodigoSucursal    = s.CodigoSucursal,
    CodigoMoneda      = s.CodigoMoneda,
    LoteCargaId       = s.LoteCargaId
WHEN NOT MATCHED THEN
    INSERT (IdCuenta, NumeroCuenta, TipoCuenta, FechaApertura, Estado,
            EstadoDescripcion, IdCliente, CodigoSucursal, CodigoMoneda, LoteCargaId)
    VALUES (s.IdCuenta, s.NumeroCuenta, s.TipoCuenta, s.FechaApertura, s.Estado,
            s.EstadoDescripcion, s.IdCliente, s.CodigoSucursal, s.CodigoMoneda, s.LoteCargaId)
OUTPUT 'DimCuenta', $action INTO #Cambios;

/* ============================ 7) DimSaldoCuenta ============================ */
MERGE gold.DimSaldoCuenta t
USING (
    SELECT
        dc.CuentaKey,
        dm.MonedaKey,
        si.IdSaldoInicial,
        si.IdCuenta,
        si.FechaSaldoInicial,
        si.SaldoInicial,
        si.LoteCargaId
    FROM silver.SaldoInicialCuenta si
    JOIN gold.DimCuenta dc ON dc.IdCuenta = si.IdCuenta
    JOIN gold.DimMoneda dm ON dm.IdMoneda = si.IdMoneda
    WHERE si.LoteCargaId IN (SELECT LoteCargaId FROM #Lotes)) s
    ON t.CuentaKey = s.CuentaKey
WHEN MATCHED THEN UPDATE SET
    MonedaKey         = s.MonedaKey,
    IdSaldoInicial    = s.IdSaldoInicial,
    FechaSaldoInicial = s.FechaSaldoInicial,
    SaldoInicial      = s.SaldoInicial,
    LoteCargaId       = s.LoteCargaId
WHEN NOT MATCHED THEN
    INSERT (CuentaKey, MonedaKey, IdSaldoInicial, IdCuenta, FechaSaldoInicial, SaldoInicial, LoteCargaId)
    VALUES (s.CuentaKey, s.MonedaKey, s.IdSaldoInicial, s.IdCuenta, s.FechaSaldoInicial, s.SaldoInicial, s.LoteCargaId)
OUTPUT 'DimSaldoCuenta', $action INTO #Cambios;

/* ============================== Resultado ============================== */
SELECT
    d.Dimension,
    SUM(IIF(c.Accion = 'INSERT', 1, 0)) AS Nuevas,
    SUM(IIF(c.Accion = 'UPDATE', 1, 0)) AS Actualizadas
FROM (VALUES (1, 'DimFecha'),
             (2, 'DimMoneda'),
             (3, 'DimTipoTransaccion'),
             (4, 'DimSucursal'),
             (5, 'DimCliente'),
             (6, 'DimCuenta'),
             (7, 'DimSaldoCuenta')) d (Orden, Dimension)
LEFT JOIN #Cambios c ON c.Tabla = d.Dimension
GROUP BY d.Orden, d.Dimension
ORDER BY d.Orden;
