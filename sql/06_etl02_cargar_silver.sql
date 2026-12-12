-- 06. ETL 02: bronze -> silver (limpieza y validación).
-- Por tabla: limpiar -> Regla = primera regla incumplida (NULL = válida) -> duplicados -> MERGE de las válidas.
-- Maestras: foto del último lote pendiente. TipoCambio y Transaccion: filas de todos los lotes pendientes.
USE BFN_Medallion;
SET NOCOUNT ON;

DROP TABLE IF EXISTS #Pendientes, #Cambios, #Moneda, #TipoTransaccion, #Sucursal, #Cliente,
                     #Cuenta, #SaldoInicial, #TipoCambio, #Transaccion, #Validacion;

DECLARE @Lote INT;

SELECT LoteCargaId
INTO #Pendientes
FROM etl.LoteCarga
WHERE Estado = 'BRONZE';

SELECT @Lote = MAX(LoteCargaId) FROM #Pendientes;

IF @Lote IS NULL
BEGIN
    PRINT 'No hay lotes en BRONZE.';
    RETURN;
END

CREATE TABLE #Cambios (
    Tabla  NVARCHAR(30) COLLATE DATABASE_DEFAULT,
    Accion NVARCHAR(10) COLLATE DATABASE_DEFAULT);

/* ============================== 1) Moneda ============================== */
SELECT
    BronzeId,
    IdMoneda,
    UPPER(TRIM(CodigoISO))      AS CodigoISO,
    TRIM(Nombre)                AS Nombre,
    EsBase,
    CAST(NULL AS NVARCHAR(100)) AS Regla
INTO #Moneda
FROM bronze.Moneda
WHERE LoteCargaId = @Lote;

UPDATE #Moneda SET Regla = CASE
    WHEN IdMoneda IS NULL                THEN 'IdMoneda nulo'
    WHEN LEN(ISNULL(CodigoISO, '')) <> 3 THEN 'Codigo ISO invalido'
    WHEN ISNULL(Nombre, '') = ''         THEN 'Nombre vacio'
    WHEN EsBase IS NULL                  THEN 'EsBase nulo' END;

WITH d AS (
    SELECT Regla, ROW_NUMBER() OVER (PARTITION BY IdMoneda ORDER BY BronzeId) AS n
    FROM #Moneda
    WHERE Regla IS NULL)
UPDATE d SET Regla = 'IdMoneda duplicado' WHERE n > 1;

MERGE silver.Moneda t
USING (SELECT * FROM #Moneda WHERE Regla IS NULL) s
    ON t.IdMoneda = s.IdMoneda
WHEN MATCHED AND EXISTS (
        SELECT s.CodigoISO, s.Nombre, s.EsBase
        EXCEPT
        SELECT t.CodigoISO, t.Nombre, t.EsBase)
    THEN UPDATE SET
        CodigoISO   = s.CodigoISO,
        Nombre      = s.Nombre,
        EsBase      = s.EsBase,
        LoteCargaId = @Lote
WHEN NOT MATCHED THEN
    INSERT (IdMoneda, CodigoISO, Nombre, EsBase, LoteCargaId)
    VALUES (s.IdMoneda, s.CodigoISO, s.Nombre, s.EsBase, @Lote)
OUTPUT 'Moneda', $action INTO #Cambios;

/* ========================== 2) TipoTransaccion ========================== */
SELECT
    BronzeId,
    IdTipoTransaccion,
    UPPER(TRIM(Codigo))                         AS Codigo,
    TRIM(Nombre)                                AS Nombre,
    RequiereDestino,
    UPPER(TRIM(NaturalezaOrigen))               AS NaturalezaOrigen,
    NULLIF(UPPER(TRIM(NaturalezaDestino)), '')  AS NaturalezaDestino,
    CAST(NULL AS NVARCHAR(100))                 AS Regla
INTO #TipoTransaccion
FROM bronze.TipoTransaccion
WHERE LoteCargaId = @Lote;

UPDATE #TipoTransaccion SET Regla = CASE
    WHEN IdTipoTransaccion IS NULL                          THEN 'IdTipoTransaccion nulo'
    WHEN ISNULL(Codigo, '') = '' OR ISNULL(Nombre, '') = '' THEN 'Codigo o nombre vacio'
    WHEN RequiereDestino IS NULL                            THEN 'RequiereDestino nulo'
    WHEN ISNULL(NaturalezaOrigen, '') NOT IN ('C', 'D')     THEN 'Naturaleza origen debe ser C o D'
    WHEN RequiereDestino = 1
     AND ISNULL(NaturalezaDestino, '') NOT IN ('C', 'D')    THEN 'Naturaleza destino debe ser C o D' END;

WITH d AS (
    SELECT Regla, ROW_NUMBER() OVER (PARTITION BY IdTipoTransaccion ORDER BY BronzeId) AS n
    FROM #TipoTransaccion
    WHERE Regla IS NULL)
UPDATE d SET Regla = 'IdTipoTransaccion duplicado' WHERE n > 1;

MERGE silver.TipoTransaccion t
USING (SELECT * FROM #TipoTransaccion WHERE Regla IS NULL) s
    ON t.IdTipoTransaccion = s.IdTipoTransaccion
WHEN MATCHED AND EXISTS (
        SELECT s.Codigo, s.Nombre, s.RequiereDestino, s.NaturalezaOrigen, s.NaturalezaDestino
        EXCEPT
        SELECT t.Codigo, t.Nombre, t.RequiereDestino, t.NaturalezaOrigen, t.NaturalezaDestino)
    THEN UPDATE SET
        Codigo            = s.Codigo,
        Nombre            = s.Nombre,
        RequiereDestino   = s.RequiereDestino,
        NaturalezaOrigen  = s.NaturalezaOrigen,
        NaturalezaDestino = s.NaturalezaDestino,
        LoteCargaId       = @Lote
WHEN NOT MATCHED THEN
    INSERT (IdTipoTransaccion, Codigo, Nombre, RequiereDestino,
            NaturalezaOrigen, NaturalezaDestino, LoteCargaId)
    VALUES (s.IdTipoTransaccion, s.Codigo, s.Nombre, s.RequiereDestino,
            s.NaturalezaOrigen, s.NaturalezaDestino, @Lote)
OUTPUT 'TipoTransaccion', $action INTO #Cambios;

/* ============================== 3) Sucursal ============================== */
-- Viene del archivo: todo texto. Estado es la última columna y trae el salto de línea.
SELECT
    BronzeId,
    TRIM(IdSucursal)                                                AS IdTexto,
    TRY_CONVERT(INT, TRIM(IdSucursal))                              AS IdSucursal,
    UPPER(TRIM(CodigoSucursal))                                     AS CodigoSucursal,
    TRIM(Nombre)                                                    AS Nombre,
    TRIM(Provincia)                                                 AS Provincia,
    TRIM(Canton)                                                    AS Canton,
    UPPER(TRIM(REPLACE(REPLACE(Estado, CHAR(13), ''), CHAR(10), ''))) AS Estado,
    CAST(NULL AS NVARCHAR(100))                                     AS Regla
INTO #Sucursal
FROM bronze.Sucursal
WHERE LoteCargaId = @Lote;

UPDATE #Sucursal SET Regla = CASE
    WHEN ISNULL(CodigoSucursal, '') = ''
      OR LEN(CodigoSucursal) > 10                 THEN 'Codigo de sucursal vacio o invalido'
    WHEN IdSucursal IS NULL                       THEN 'IdSucursal no numerico'
    WHEN ISNULL(Nombre, '') = ''
      OR ISNULL(Provincia, '') = ''
      OR ISNULL(Canton, '') = ''                  THEN 'Nombre, provincia o canton vacio'
    WHEN LEN(Nombre) > 100
      OR LEN(Provincia) > 50
      OR LEN(Canton) > 50                         THEN 'Texto demasiado largo'
    WHEN ISNULL(Estado, '') NOT IN ('A', 'I')     THEN 'Estado no valido' END;

WITH d AS (
    SELECT Regla, ROW_NUMBER() OVER (PARTITION BY CodigoSucursal ORDER BY BronzeId) AS n
    FROM #Sucursal
    WHERE Regla IS NULL)
UPDATE d SET Regla = 'Codigo de sucursal duplicado' WHERE n > 1;

MERGE silver.Sucursal t
USING (SELECT * FROM #Sucursal WHERE Regla IS NULL) s
    ON t.CodigoSucursal = s.CodigoSucursal
WHEN MATCHED AND EXISTS (
        SELECT s.IdSucursal, s.Nombre, s.Provincia, s.Canton, s.Estado
        EXCEPT
        SELECT t.IdSucursal, t.Nombre, t.Provincia, t.Canton, t.Estado)
    THEN UPDATE SET
        IdSucursal  = s.IdSucursal,
        Nombre      = s.Nombre,
        Provincia   = s.Provincia,
        Canton      = s.Canton,
        Estado      = s.Estado,
        LoteCargaId = @Lote
WHEN NOT MATCHED THEN
    INSERT (CodigoSucursal, IdSucursal, Nombre, Provincia, Canton, Estado, LoteCargaId)
    VALUES (s.CodigoSucursal, s.IdSucursal, s.Nombre, s.Provincia, s.Canton, s.Estado, @Lote)
OUTPUT 'Sucursal', $action INTO #Cambios;

/* ============================== 4) Cliente ============================== */
-- Datos descriptivos faltantes -> 'NO REGISTRADO' (no se excluye: perdería cuentas y transacciones válidas)
SELECT
    BronzeId,
    IdCliente,
    ISNULL(NULLIF(TRIM(Identificacion), ''), N'NO REGISTRADA') AS Identificacion,
    ISNULL(NULLIF(TRIM(Nombre), ''), N'NO REGISTRADO')         AS Nombre,
    ISNULL(NULLIF(TRIM(Apellido), ''), N'NO REGISTRADO')       AS Apellido,
    CASE WHEN LOWER(TRIM(Correo)) LIKE '%_@_%._%' AND TRIM(Correo) NOT LIKE '% %'
         THEN LOWER(TRIM(Correo))
         ELSE N'NO REGISTRADO' END                             AS Correo,
    ISNULL(NULLIF(TRIM(Telefono), ''), N'NO REGISTRADO')       AS Telefono,
    FechaNacimiento,
    FechaRegistro,
    UPPER(TRIM(Estado))                                        AS Estado,
    CAST(NULL AS NVARCHAR(100))                                AS Regla
INTO #Cliente
FROM bronze.Cliente
WHERE LoteCargaId = @Lote;

UPDATE #Cliente SET Regla = CASE
    WHEN IdCliente IS NULL                    THEN 'IdCliente nulo'
    WHEN FechaRegistro IS NULL                THEN 'Fecha de registro nula'
    WHEN ISNULL(Estado, '') NOT IN ('A', 'I') THEN 'Estado no valido' END;

WITH d AS (
    SELECT Regla, ROW_NUMBER() OVER (PARTITION BY IdCliente ORDER BY BronzeId) AS n
    FROM #Cliente
    WHERE Regla IS NULL)
UPDATE d SET Regla = 'IdCliente duplicado' WHERE n > 1;

MERGE silver.Cliente t
USING (SELECT * FROM #Cliente WHERE Regla IS NULL) s
    ON t.IdCliente = s.IdCliente
WHEN MATCHED AND EXISTS (
        SELECT s.Identificacion, s.Nombre, s.Apellido, s.Correo, s.Telefono,
               s.FechaNacimiento, s.FechaRegistro, s.Estado
        EXCEPT
        SELECT t.Identificacion, t.Nombre, t.Apellido, t.Correo, t.Telefono,
               t.FechaNacimiento, t.FechaRegistro, t.Estado)
    THEN UPDATE SET
        Identificacion  = s.Identificacion,
        Nombre          = s.Nombre,
        Apellido        = s.Apellido,
        Correo          = s.Correo,
        Telefono        = s.Telefono,
        FechaNacimiento = s.FechaNacimiento,
        FechaRegistro   = s.FechaRegistro,
        Estado          = s.Estado,
        LoteCargaId     = @Lote
WHEN NOT MATCHED THEN
    INSERT (IdCliente, Identificacion, Nombre, Apellido, Correo, Telefono,
            FechaNacimiento, FechaRegistro, Estado, LoteCargaId)
    VALUES (s.IdCliente, s.Identificacion, s.Nombre, s.Apellido, s.Correo, s.Telefono,
            s.FechaNacimiento, s.FechaRegistro, s.Estado, @Lote)
OUTPUT 'Cliente', $action INTO #Cambios;

/* ============================== 5) Cuenta ============================== */
SELECT
    BronzeId,
    IdCuenta,
    UPPER(TRIM(NumeroCuenta))   AS NumeroCuenta,
    IdCliente,
    UPPER(TRIM(CodigoSucursal)) AS CodigoSucursal,
    IdMoneda,
    UPPER(TRIM(TipoCuenta))     AS TipoCuenta,
    FechaApertura,
    UPPER(TRIM(Estado))         AS Estado,
    CAST(NULL AS NVARCHAR(100)) AS Regla
INTO #Cuenta
FROM bronze.Cuenta
WHERE LoteCargaId = @Lote;

UPDATE c SET Regla = CASE
    WHEN c.IdCuenta IS NULL                                      THEN 'IdCuenta nulo'
    WHEN ISNULL(c.NumeroCuenta, '') = ''                         THEN 'Numero de cuenta vacio'
    WHEN cl.IdCliente IS NULL                                    THEN 'Cliente nulo o no existe'
    WHEN su.CodigoSucursal IS NULL                               THEN 'Sucursal nula o no existe'
    WHEN mo.IdMoneda IS NULL                                     THEN 'Moneda nula o no existe'
    WHEN ISNULL(c.TipoCuenta, '') NOT IN ('AHORRO', 'CORRIENTE') THEN 'Tipo de cuenta no valido'
    WHEN c.FechaApertura IS NULL                                 THEN 'Fecha de apertura nula'
    WHEN ISNULL(c.Estado, '') NOT IN ('A', 'I', 'C')             THEN 'Estado no valido' END
FROM #Cuenta c
LEFT JOIN silver.Cliente cl  ON cl.IdCliente = c.IdCliente
LEFT JOIN silver.Sucursal su ON su.CodigoSucursal = c.CodigoSucursal
LEFT JOIN silver.Moneda mo   ON mo.IdMoneda = c.IdMoneda;

WITH d AS (
    SELECT Regla, ROW_NUMBER() OVER (PARTITION BY IdCuenta ORDER BY BronzeId) AS n
    FROM #Cuenta
    WHERE Regla IS NULL)
UPDATE d SET Regla = 'IdCuenta duplicado' WHERE n > 1;

WITH d AS (
    SELECT Regla, ROW_NUMBER() OVER (PARTITION BY NumeroCuenta ORDER BY BronzeId) AS n
    FROM #Cuenta
    WHERE Regla IS NULL)
UPDATE d SET Regla = 'Numero de cuenta duplicado' WHERE n > 1;

MERGE silver.Cuenta t
USING (SELECT * FROM #Cuenta WHERE Regla IS NULL) s
    ON t.IdCuenta = s.IdCuenta
WHEN MATCHED AND EXISTS (
        SELECT s.NumeroCuenta, s.IdCliente, s.CodigoSucursal, s.IdMoneda,
               s.TipoCuenta, s.FechaApertura, s.Estado
        EXCEPT
        SELECT t.NumeroCuenta, t.IdCliente, t.CodigoSucursal, t.IdMoneda,
               t.TipoCuenta, t.FechaApertura, t.Estado)
    THEN UPDATE SET
        NumeroCuenta   = s.NumeroCuenta,
        IdCliente      = s.IdCliente,
        CodigoSucursal = s.CodigoSucursal,
        IdMoneda       = s.IdMoneda,
        TipoCuenta     = s.TipoCuenta,
        FechaApertura  = s.FechaApertura,
        Estado         = s.Estado,
        LoteCargaId    = @Lote
WHEN NOT MATCHED THEN
    INSERT (IdCuenta, NumeroCuenta, IdCliente, CodigoSucursal, IdMoneda,
            TipoCuenta, FechaApertura, Estado, LoteCargaId)
    VALUES (s.IdCuenta, s.NumeroCuenta, s.IdCliente, s.CodigoSucursal, s.IdMoneda,
            s.TipoCuenta, s.FechaApertura, s.Estado, @Lote)
OUTPUT 'Cuenta', $action INTO #Cambios;

/* ======================== 6) SaldoInicialCuenta ======================== */
-- Uno por cuenta: el más antiguo
SELECT
    BronzeId,
    IdSaldoInicial,
    IdCuenta,
    FechaSaldoInicial,
    SaldoInicial,
    IdMoneda,
    CAST(NULL AS NVARCHAR(100)) AS Regla
INTO #SaldoInicial
FROM bronze.SaldoInicialCuenta
WHERE LoteCargaId = @Lote;

UPDATE si SET Regla = CASE
    WHEN cu.IdCuenta IS NULL                               THEN 'Cuenta nula o no existe'
    WHEN si.FechaSaldoInicial IS NULL                      THEN 'Fecha de saldo inicial nula'
    WHEN si.SaldoInicial IS NULL OR si.SaldoInicial < 0    THEN 'Saldo inicial nulo o negativo'
    WHEN si.IdMoneda IS NULL OR si.IdMoneda <> cu.IdMoneda THEN 'Moneda distinta a la de la cuenta' END
FROM #SaldoInicial si
LEFT JOIN silver.Cuenta cu ON cu.IdCuenta = si.IdCuenta;

WITH d AS (
    SELECT Regla, ROW_NUMBER() OVER (PARTITION BY IdCuenta ORDER BY FechaSaldoInicial, IdSaldoInicial) AS n
    FROM #SaldoInicial
    WHERE Regla IS NULL)
UPDATE d SET Regla = 'Saldo inicial repetido (se usa el mas antiguo)' WHERE n > 1;

MERGE silver.SaldoInicialCuenta t
USING (SELECT * FROM #SaldoInicial WHERE Regla IS NULL) s
    ON t.IdCuenta = s.IdCuenta
WHEN MATCHED AND EXISTS (
        SELECT s.IdSaldoInicial, s.FechaSaldoInicial, s.SaldoInicial, s.IdMoneda
        EXCEPT
        SELECT t.IdSaldoInicial, t.FechaSaldoInicial, t.SaldoInicial, t.IdMoneda)
    THEN UPDATE SET
        IdSaldoInicial    = s.IdSaldoInicial,
        FechaSaldoInicial = s.FechaSaldoInicial,
        SaldoInicial      = s.SaldoInicial,
        IdMoneda          = s.IdMoneda,
        LoteCargaId       = @Lote
WHEN NOT MATCHED THEN
    INSERT (IdCuenta, IdSaldoInicial, FechaSaldoInicial, SaldoInicial, IdMoneda, LoteCargaId)
    VALUES (s.IdCuenta, s.IdSaldoInicial, s.FechaSaldoInicial, s.SaldoInicial, s.IdMoneda, @Lote)
OUTPUT 'SaldoInicialCuenta', $action INTO #Cambios;

/* ============================= 7) TipoCambio ============================= */
-- Fecha solo yyyy-mm-dd. Referencia es la última columna y trae el salto de línea.
SELECT
    BronzeId,
    TRIM(FechaTipoCambio)                                                 AS FechaTexto,
    CASE WHEN TRIM(FechaTipoCambio) LIKE '[12][0-9][0-9][0-9]-[01][0-9]-[0-3][0-9]'
         THEN TRY_CONVERT(DATE, TRIM(FechaTipoCambio), 23) END            AS Fecha,
    UPPER(TRIM(CodigoMoneda))                                             AS CodigoMoneda,
    TRY_CONVERT(DECIMAL(18,4), REPLACE(TRIM(TipoCambioCRC), ',', '.'))    AS TipoCambioCRC,
    TRIM(Fuente)                                                          AS Fuente,
    TRIM(REPLACE(REPLACE(Referencia, CHAR(13), ''), CHAR(10), ''))        AS Referencia,
    CAST(NULL AS NVARCHAR(100))                                           AS Regla
INTO #TipoCambio
FROM bronze.TipoCambio
WHERE LoteCargaId IN (SELECT LoteCargaId FROM #Pendientes);

UPDATE t SET Regla = CASE
    WHEN t.Fecha IS NULL                                 THEN 'Fecha nula o invalida'
    WHEN mo.IdMoneda IS NULL                             THEN 'Moneda no existe'
    WHEN mo.EsBase = 1                                   THEN 'La moneda base no lleva tipo de cambio'
    WHEN t.TipoCambioCRC IS NULL OR t.TipoCambioCRC <= 0 THEN 'Tipo de cambio nulo o menor o igual a cero'
    WHEN EXISTS (SELECT 1
                 FROM silver.TipoCambio s
                 WHERE s.Fecha = t.Fecha
                   AND s.CodigoMoneda = t.CodigoMoneda)  THEN 'Tipo de cambio ya cargado' END
FROM #TipoCambio t
LEFT JOIN silver.Moneda mo ON mo.CodigoISO = t.CodigoMoneda;

WITH d AS (
    SELECT Regla, ROW_NUMBER() OVER (PARTITION BY Fecha, CodigoMoneda ORDER BY BronzeId) AS n
    FROM #TipoCambio
    WHERE Regla IS NULL)
UPDATE d SET Regla = 'Fecha y moneda duplicadas' WHERE n > 1;

INSERT INTO silver.TipoCambio (Fecha, CodigoMoneda, TipoCambioCRC, Fuente, Referencia, LoteCargaId)
OUTPUT 'TipoCambio', 'INSERT' INTO #Cambios
SELECT Fecha, CodigoMoneda, TipoCambioCRC, Fuente, Referencia, @Lote
FROM #TipoCambio
WHERE Regla IS NULL;

/* ============================= 8) Transaccion ============================= */
-- Fecha solo yyyy-mm-dd hh:mi:ss. Formatos como 31/12/2025 o 12-30-2025 son ambiguos y no se adivinan.
SELECT
    BronzeId,
    IdRegistroOrigen,
    IdTransaccion,
    IdCuentaOrigen,
    IdCuentaDestino,
    UPPER(TRIM(CodigoSucursal))  AS CodigoSucursal,
    IdTipoTransaccion,
    IdMoneda,
    CASE WHEN TRIM(FechaTransaccion) LIKE '[12][0-9][0-9][0-9]-[01][0-9]-[0-3][0-9] [0-2][0-9]:[0-5][0-9]:[0-5][0-9]'
         THEN TRY_CONVERT(DATETIME2(0), TRIM(FechaTransaccion), 120) END AS FechaTransaccion,
    FechaRegistro,
    Monto,
    TRIM(Descripcion)            AS Descripcion,
    TRIM(NumeroReferencia)       AS NumeroReferencia,
    UPPER(TRIM(Estado))          AS Estado,
    CAST(NULL AS NVARCHAR(100))  AS Regla
INTO #Transaccion
FROM bronze.Transaccion
WHERE LoteCargaId IN (SELECT LoteCargaId FROM #Pendientes);

UPDATE t SET Regla = CASE
    WHEN t.IdTransaccion IS NULL                                  THEN 'IdTransaccion nulo'
    WHEN co.IdCuenta IS NULL                                      THEN 'Cuenta origen nula o no existe'
    WHEN tt.IdTipoTransaccion IS NULL                             THEN 'Tipo de transaccion nulo o no existe'
    WHEN mo.IdMoneda IS NULL                                      THEN 'Moneda nula o no existe'
    WHEN su.CodigoSucursal IS NULL                                THEN 'Sucursal nula o no existe'
    WHEN t.FechaTransaccion IS NULL                               THEN 'Fecha nula o con formato invalido'
    WHEN t.FechaRegistro IS NULL                                  THEN 'Fecha de registro nula'
    WHEN t.FechaTransaccion > t.FechaRegistro                     THEN 'Fecha posterior a la fecha de registro'
    WHEN t.Monto IS NULL OR t.Monto <= 0                          THEN 'Monto nulo, cero o negativo'
    WHEN ISNULL(t.Estado, '') NOT IN ('A', 'P')                   THEN 'Estado no valido'
    WHEN tt.RequiereDestino = 1 AND t.IdCuentaDestino IS NULL     THEN 'Transferencia sin cuenta destino'
    WHEN tt.RequiereDestino = 0 AND t.IdCuentaDestino IS NOT NULL THEN 'El tipo no lleva cuenta destino'
    WHEN t.IdCuentaDestino IS NOT NULL AND cd.IdCuenta IS NULL    THEN 'Cuenta destino no existe'
    WHEN t.IdCuentaDestino = t.IdCuentaOrigen                     THEN 'Cuenta origen igual a destino'
    WHEN co.IdMoneda <> t.IdMoneda OR cd.IdMoneda <> t.IdMoneda   THEN 'Moneda distinta a la de la cuenta'
    WHEN mo.EsBase = 0 AND tc.Fecha IS NULL                       THEN 'Sin tipo de cambio para la fecha'
    WHEN EXISTS (SELECT 1
                 FROM silver.Transaccion s
                 WHERE s.IdTransaccion = t.IdTransaccion)         THEN 'IdTransaccion ya cargado' END
FROM #Transaccion t
LEFT JOIN silver.Cuenta co          ON co.IdCuenta = t.IdCuentaOrigen
LEFT JOIN silver.Cuenta cd          ON cd.IdCuenta = t.IdCuentaDestino
LEFT JOIN silver.TipoTransaccion tt ON tt.IdTipoTransaccion = t.IdTipoTransaccion
LEFT JOIN silver.Moneda mo          ON mo.IdMoneda = t.IdMoneda
LEFT JOIN silver.Sucursal su        ON su.CodigoSucursal = t.CodigoSucursal
LEFT JOIN silver.TipoCambio tc      ON tc.Fecha = CAST(t.FechaTransaccion AS DATE)
                                   AND tc.CodigoMoneda = mo.CodigoISO;

-- Repetido en la carga: se queda el primero registrado en la fuente
WITH d AS (
    SELECT Regla, ROW_NUMBER() OVER (PARTITION BY IdTransaccion ORDER BY IdRegistroOrigen) AS n
    FROM #Transaccion
    WHERE Regla IS NULL)
UPDATE d SET Regla = 'IdTransaccion duplicado en la carga' WHERE n > 1;

INSERT INTO silver.Transaccion (
    IdTransaccion, IdRegistroOrigen, IdCuentaOrigen, IdCuentaDestino, CodigoSucursal,
    IdTipoTransaccion, IdMoneda, FechaTransaccion, FechaRegistro, Monto,
    Descripcion, NumeroReferencia, Estado, LoteCargaId)
OUTPUT 'Transaccion', 'INSERT' INTO #Cambios
SELECT
    IdTransaccion, IdRegistroOrigen, IdCuentaOrigen, IdCuentaDestino, CodigoSucursal,
    IdTipoTransaccion, IdMoneda, FechaTransaccion, FechaRegistro, Monto,
    Descripcion, NumeroReferencia, Estado, @Lote
FROM #Transaccion
WHERE Regla IS NULL;

UPDATE etl.LoteCarga
SET Estado = 'SILVER'
WHERE LoteCargaId IN (SELECT LoteCargaId FROM #Pendientes);

/* ============================== Resultado ============================== */
SELECT 1 AS Orden, 'Moneda' AS Tabla, BronzeId, CONCAT('IdMoneda=', IdMoneda) AS Clave, Regla
INTO #Validacion
FROM #Moneda
UNION ALL SELECT 2, 'TipoTransaccion', BronzeId, CONCAT('IdTipoTransaccion=', IdTipoTransaccion), Regla
          FROM #TipoTransaccion
UNION ALL SELECT 3, 'Sucursal', BronzeId, CONCAT('Codigo=', CodigoSucursal, ' Id=', IdTexto), Regla
          FROM #Sucursal
UNION ALL SELECT 4, 'Cliente', BronzeId, CONCAT('IdCliente=', IdCliente), Regla
          FROM #Cliente
UNION ALL SELECT 5, 'Cuenta', BronzeId, CONCAT('IdCuenta=', IdCuenta), Regla
          FROM #Cuenta
UNION ALL SELECT 6, 'SaldoInicialCuenta', BronzeId, CONCAT('IdCuenta=', IdCuenta), Regla
          FROM #SaldoInicial
UNION ALL SELECT 7, 'TipoCambio', BronzeId, CONCAT('Fecha=', FechaTexto, ' Moneda=', CodigoMoneda), Regla
          FROM #TipoCambio
UNION ALL SELECT 8, 'Transaccion', BronzeId, CONCAT('IdRegistroOrigen=', IdRegistroOrigen, ' IdTransaccion=', IdTransaccion), Regla
          FROM #Transaccion;

-- Resumen por tabla
SELECT
    t.Tabla,
    COUNT(v.BronzeId)                  AS Leidas,
    COUNT(v.BronzeId) - COUNT(v.Regla) AS Validas,
    COUNT(v.Regla)                     AS Excluidas,
    (SELECT COUNT(*) FROM #Cambios c WHERE c.Tabla = t.Tabla AND c.Accion = 'INSERT') AS Nuevas,
    (SELECT COUNT(*) FROM #Cambios c WHERE c.Tabla = t.Tabla AND c.Accion = 'UPDATE') AS Actualizadas
FROM (VALUES (1, 'Moneda'),
             (2, 'TipoTransaccion'),
             (3, 'Sucursal'),
             (4, 'Cliente'),
             (5, 'Cuenta'),
             (6, 'SaldoInicialCuenta'),
             (7, 'TipoCambio'),
             (8, 'Transaccion')) t (Orden, Tabla)
LEFT JOIN #Validacion v ON v.Tabla = t.Tabla
GROUP BY t.Orden, t.Tabla
ORDER BY t.Orden;

-- Filas excluidas y la regla que incumplieron
SELECT Tabla, Clave, Regla AS ReglaIncumplida
FROM #Validacion
WHERE Regla IS NOT NULL
ORDER BY Orden, BronzeId;
