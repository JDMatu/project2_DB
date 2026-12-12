-- 10. Verificación (ejecutar después de cada carga). La sección 3 debe salir toda en OK.
USE BFN_Medallion;

-- 1) Lotes y filas de transacciones por capa
SELECT
    l.LoteCargaId,
    l.Estado,
    l.FechaInicio,
    l.FechaFin,
    (SELECT COUNT(*) FROM bronze.Transaccion b  WHERE b.LoteCargaId = l.LoteCargaId) AS TrxBronze,
    (SELECT COUNT(*) FROM silver.Transaccion s  WHERE s.LoteCargaId = l.LoteCargaId) AS TrxSilver,
    (SELECT COUNT(*) FROM gold.FactTransaccion f WHERE f.LoteCargaId = l.LoteCargaId) AS MovimientosGold,
    (SELECT COUNT(*) FROM silver.TipoCambio s   WHERE s.LoteCargaId = l.LoteCargaId) AS TipoCambioSilver
FROM etl.LoteCarga l
ORDER BY l.LoteCargaId;

-- 2) Totales en gold
SELECT
    (SELECT COUNT(*) FROM gold.DimFecha)           AS DimFecha,
    (SELECT COUNT(*) FROM gold.DimMoneda)          AS DimMoneda,
    (SELECT COUNT(*) FROM gold.DimTipoTransaccion) AS DimTipoTransaccion,
    (SELECT COUNT(*) FROM gold.DimSucursal)        AS DimSucursal,
    (SELECT COUNT(*) FROM gold.DimCliente)         AS DimCliente,
    (SELECT COUNT(*) FROM gold.DimCuenta)          AS DimCuenta,
    (SELECT COUNT(*) FROM gold.DimSaldoCuenta)     AS DimSaldoCuenta,
    (SELECT COUNT(*) FROM gold.FactTransaccion)    AS FactTransaccion,
    (SELECT COUNT(*) FROM gold.FactSaldoCuenta)    AS FactSaldoCuenta;

-- 3) Integridad
WITH S AS (
    SELECT
        fs.CuentaKey,
        fs.SaldoInicial,
        fs.SaldoFinal,
        fs.TotalCreditos,
        fs.TotalDebitos,
        LAG(fs.SaldoFinal) OVER (PARTITION BY fs.CuentaKey ORDER BY fs.FechaCierreKey) AS FinalAnterior,
        ROW_NUMBER() OVER (PARTITION BY fs.CuentaKey ORDER BY fs.FechaCierreKey)       AS NumMes
    FROM gold.FactSaldoCuenta fs)
SELECT Prueba, IIF(Fallas = 0, 'OK', 'FALLA') AS Resultado, Fallas
FROM (
    SELECT 1 AS Orden, 'Sin IdTransaccion repetido en silver' AS Prueba,
        (SELECT COUNT(*)
         FROM (SELECT IdTransaccion FROM silver.Transaccion
               GROUP BY IdTransaccion HAVING COUNT(*) > 1) x) AS Fallas

    UNION ALL SELECT 2, 'Sin movimientos repetidos en gold',
        (SELECT COUNT(*)
         FROM (SELECT IdTransaccion FROM gold.FactTransaccion
               GROUP BY IdTransaccion, TipoMovimiento HAVING COUNT(*) > 1) x)

    UNION ALL SELECT 3, 'Toda transaccion de silver esta en gold',
        (SELECT COUNT(*)
         FROM silver.Transaccion t
         WHERE NOT EXISTS (SELECT 1 FROM gold.FactTransaccion f WHERE f.IdTransaccion = t.IdTransaccion))

    UNION ALL SELECT 4, 'Movimientos = transacciones + transferencias',
        ABS((SELECT COUNT(*) FROM gold.FactTransaccion)
            - (SELECT COUNT(*) FROM silver.Transaccion)
            - (SELECT COUNT(*) FROM silver.Transaccion WHERE IdCuentaDestino IS NOT NULL))

    UNION ALL SELECT 5, 'Transferencia: debito origen = credito destino',
        (SELECT COUNT(*)
         FROM (SELECT IdTransaccion FROM gold.FactTransaccion
               GROUP BY IdTransaccion
               HAVING COUNT(*) = 2 AND SUM(MontoNeto) <> 0) x)

    UNION ALL SELECT 6, 'MontoCRC = monto x tipo de cambio',
        (SELECT COUNT(*)
         FROM gold.FactTransaccion
         WHERE MontoCRC <> ROUND(MontoOriginal * TipoCambioCRC, 2))

    UNION ALL SELECT 7, 'SaldoFinal = SaldoInicial + creditos - debitos',
        (SELECT COUNT(*) FROM S WHERE SaldoFinal <> SaldoInicial + TotalCreditos - TotalDebitos)

    UNION ALL SELECT 8, 'SaldoInicial = SaldoFinal del mes anterior',
        (SELECT COUNT(*) FROM S WHERE NumMes > 1 AND SaldoInicial <> FinalAnterior)

    UNION ALL SELECT 9, 'Primer mes = saldo inicial de la cuenta',
        (SELECT COUNT(*)
         FROM S
         JOIN gold.DimSaldoCuenta d ON d.CuentaKey = S.CuentaKey
         WHERE S.NumMes = 1 AND S.SaldoInicial <> d.SaldoInicial)

    UNION ALL SELECT 10, 'Solo aprobadas afectan saldos',
        ABS((SELECT ISNULL(SUM(TotalCreditos + TotalDebitos), 0) FROM gold.FactSaldoCuenta)
            - (SELECT ISNULL(SUM(MontoOriginal), 0) FROM gold.FactTransaccion WHERE Estado = 'A'))

    UNION ALL SELECT 11, 'Cada cuenta tiene saldo en todos sus meses',
        (SELECT COUNT(*)
         FROM gold.DimSaldoCuenta d
         CROSS JOIN (SELECT DISTINCT FechaCierreKey FROM gold.FactSaldoCuenta) m
         WHERE m.FechaCierreKey >= CONVERT(INT, CONVERT(CHAR(8), EOMONTH(d.FechaSaldoInicial), 112))
           AND NOT EXISTS (SELECT 1
                           FROM gold.FactSaldoCuenta fs
                           WHERE fs.CuentaKey = d.CuentaKey
                             AND fs.FechaCierreKey = m.FechaCierreKey))
) p
ORDER BY Orden;

-- 4) Transacciones de bronze que no pasaron a silver (la regla la muestra el script 06)
SELECT
    b.LoteCargaId,
    b.IdRegistroOrigen,
    b.IdTransaccion,
    b.IdCuentaOrigen,
    b.IdCuentaDestino,
    b.CodigoSucursal,
    b.IdTipoTransaccion,
    b.IdMoneda,
    b.FechaTransaccion,
    b.FechaRegistro,
    b.Monto,
    b.Estado
FROM bronze.Transaccion b
WHERE NOT EXISTS (SELECT 1 FROM silver.Transaccion s WHERE s.IdRegistroOrigen = b.IdRegistroOrigen)
ORDER BY b.IdRegistroOrigen;

-- 5) Transferencia en USD con sus dos movimientos
SELECT
    f.IdTransaccion,
    f.TipoMovimiento,
    c.NumeroCuenta,
    cl.NombreCompleto,
    f.Naturaleza,
    m.CodigoISO,
    f.MontoOriginal,
    f.TipoCambioCRC,
    f.MontoCRC,
    f.MontoNeto,
    f.MontoNetoCRC
FROM gold.FactTransaccion f
JOIN gold.DimCuenta c   ON c.CuentaKey = f.CuentaKey
JOIN gold.DimCliente cl ON cl.ClienteKey = f.ClienteKey
JOIN gold.DimMoneda m   ON m.MonedaKey = f.MonedaKey
WHERE f.IdTransaccion = 1;

-- 6) Saldos mensuales de cuentas de ejemplo (100301 aparece tras la carga incremental)
SELECT
    c.IdCuenta,
    c.CodigoMoneda,
    d.AnioMes,
    fs.SaldoInicial,
    fs.TotalCreditos,
    fs.TotalDebitos,
    fs.SaldoFinal,
    fs.CantidadMovimientos,
    fs.TipoCambioCierre,
    fs.SaldoFinalCRC
FROM gold.FactSaldoCuenta fs
JOIN gold.DimCuenta c ON c.CuentaKey = fs.CuentaKey
JOIN gold.DimFecha d  ON d.FechaKey = fs.FechaCierreKey
WHERE c.IdCuenta IN (100001, 100003, 100007, 100009, 100301)
ORDER BY c.IdCuenta, d.Fecha;
