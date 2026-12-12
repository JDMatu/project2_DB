-- 09. ETL 02: gold, FactSaldoCuenta (cuenta x mes). Solo movimientos aprobados (A).
-- Saldo inicial del 1er mes = saldo inicial de la cuenta; siguientes = saldo final del mes anterior.
-- CRC con el último tipo de cambio hasta el cierre del mes.
-- Incremental: se recalcula desde el mes más antiguo afectado por lo nuevo (movimientos, saldos iniciales o tipos de cambio).
USE BFN_Medallion;
SET NOCOUNT ON;

DROP TABLE IF EXISTS #Lotes, #Meses, #Movimientos, #Base, #Saldos;

SELECT LoteCargaId
INTO #Lotes
FROM etl.LoteCarga
WHERE Estado = 'SILVER';

IF NOT EXISTS (SELECT 1 FROM #Lotes)
BEGIN
    PRINT 'No hay lotes en SILVER.';
    RETURN;
END

DECLARE @Lote       INT = (SELECT MAX(LoteCargaId) FROM #Lotes),
        @Desde      DATE,
        @Hasta      DATE,
        @UltimoMes  DATE,
        @Borrados   INT = 0,
        @Insertados INT = 0;

-- 1) Primer mes afectado
SELECT @Desde = MIN(Mes)
FROM (
    SELECT DATEFROMPARTS(f.Anio, f.Mes, 1) AS Mes
    FROM gold.FactTransaccion ft
    JOIN gold.DimFecha f ON f.FechaKey = ft.FechaKey
    WHERE ft.Estado = 'A'
      AND ft.LoteCargaId IN (SELECT LoteCargaId FROM #Lotes)
    UNION ALL
    SELECT DATEFROMPARTS(YEAR(FechaSaldoInicial), MONTH(FechaSaldoInicial), 1)
    FROM gold.DimSaldoCuenta
    WHERE LoteCargaId IN (SELECT LoteCargaId FROM #Lotes)
    UNION ALL
    SELECT DATEFROMPARTS(YEAR(Fecha), MONTH(Fecha), 1)
    FROM silver.TipoCambio
    WHERE LoteCargaId IN (SELECT LoteCargaId FROM #Lotes)) x;

IF @Desde IS NULL
    PRINT 'Nada nuevo: los saldos no cambian.';
ELSE
BEGIN
    -- 2) Sin huecos desde el último mes ya calculado
    SELECT @UltimoMes = DATEFROMPARTS(YEAR(MAX(f.Fecha)), MONTH(MAX(f.Fecha)), 1)
    FROM gold.FactSaldoCuenta fs
    JOIN gold.DimFecha f ON f.FechaKey = fs.FechaCierreKey;

    IF DATEADD(MONTH, 1, @UltimoMes) < @Desde
        SET @Desde = DATEADD(MONTH, 1, @UltimoMes);

    -- 3) Último mes: último movimiento aprobado, último saldo inicial o último ya calculado
    SELECT @Hasta = MAX(Mes)
    FROM (
        SELECT DATEFROMPARTS(f.Anio, f.Mes, 1) AS Mes
        FROM gold.FactTransaccion ft
        JOIN gold.DimFecha f ON f.FechaKey = ft.FechaKey
        WHERE ft.Estado = 'A'
        UNION ALL
        SELECT DATEFROMPARTS(YEAR(FechaSaldoInicial), MONTH(FechaSaldoInicial), 1)
        FROM gold.DimSaldoCuenta
        UNION ALL
        SELECT @UltimoMes) x;

    -- 4) Borrar desde @Desde y recalcular
    DELETE fs
    FROM gold.FactSaldoCuenta fs
    JOIN gold.DimFecha f ON f.FechaKey = fs.FechaCierreKey
    WHERE f.Fecha >= @Desde;

    SET @Borrados = @@ROWCOUNT;

    SELECT
        Fecha          AS Mes,
        EOMONTH(Fecha) AS Cierre
    INTO #Meses
    FROM gold.DimFecha
    WHERE DiaMes = 1
      AND Fecha BETWEEN @Desde AND @Hasta;

    SELECT
        ft.CuentaKey,
        DATEFROMPARTS(f.Anio, f.Mes, 1)                     AS Mes,
        SUM(IIF(ft.Naturaleza = 'C', ft.MontoOriginal, 0))  AS Creditos,
        SUM(IIF(ft.Naturaleza = 'D', ft.MontoOriginal, 0))  AS Debitos,
        COUNT(*)                                            AS Movimientos
    INTO #Movimientos
    FROM gold.FactTransaccion ft
    JOIN gold.DimFecha f ON f.FechaKey = ft.FechaKey
    WHERE ft.Estado = 'A'
      AND f.Fecha BETWEEN @Desde AND EOMONTH(@Hasta)
    GROUP BY ft.CuentaKey, DATEFROMPARTS(f.Anio, f.Mes, 1);

    -- 5) Base: saldo inicial si la cuenta empieza en el rango; si no, saldo final del mes anterior a @Desde
    SELECT
        s.CuentaKey,
        DATEFROMPARTS(YEAR(s.FechaSaldoInicial), MONTH(s.FechaSaldoInicial), 1) AS PrimerMes,
        IIF(DATEFROMPARTS(YEAR(s.FechaSaldoInicial), MONTH(s.FechaSaldoInicial), 1) >= @Desde,
            s.SaldoInicial,
            a.SaldoFinal)                                                         AS SaldoBase
    INTO #Base
    FROM gold.DimSaldoCuenta s
    LEFT JOIN gold.FactSaldoCuenta a
           ON a.CuentaKey = s.CuentaKey
          AND a.FechaCierreKey = CONVERT(INT, CONVERT(CHAR(8), EOMONTH(DATEADD(MONTH, -1, @Desde)), 112));

    -- 6) SaldoFinal = base + acumulado de (créditos - débitos); SaldoInicial = SaldoFinal - créditos + débitos
    SELECT
        b.CuentaKey,
        m.Cierre,
        ISNULL(mv.Creditos, 0)    AS Creditos,
        ISNULL(mv.Debitos, 0)     AS Debitos,
        ISNULL(mv.Movimientos, 0) AS Movimientos,
        b.SaldoBase + SUM(ISNULL(mv.Creditos, 0) - ISNULL(mv.Debitos, 0))
            OVER (PARTITION BY b.CuentaKey ORDER BY m.Mes ROWS UNBOUNDED PRECEDING) AS SaldoFinal
    INTO #Saldos
    FROM #Base b
    JOIN #Meses m ON m.Mes >= b.PrimerMes
    LEFT JOIN #Movimientos mv
           ON mv.CuentaKey = b.CuentaKey
          AND mv.Mes = m.Mes;

    INSERT INTO gold.FactSaldoCuenta (
        FechaCierreKey, CuentaKey, ClienteKey, SucursalKey, MonedaKey,
        SaldoInicial, TotalCreditos, TotalDebitos, SaldoFinal, CantidadMovimientos,
        TipoCambioCierre, SaldoInicialCRC, SaldoFinalCRC, LoteCargaId)
    SELECT
        CONVERT(INT, CONVERT(CHAR(8), s.Cierre, 112)),
        s.CuentaKey,
        cl.ClienteKey,
        su.SucursalKey,
        mo.MonedaKey,
        s.SaldoFinal - s.Creditos + s.Debitos,
        s.Creditos,
        s.Debitos,
        s.SaldoFinal,
        s.Movimientos,
        tc.TipoCambio,
        ROUND((s.SaldoFinal - s.Creditos + s.Debitos) * tc.TipoCambio, 2),
        ROUND(s.SaldoFinal * tc.TipoCambio, 2),
        @Lote
    FROM #Saldos s
    JOIN gold.DimCuenta c    ON c.CuentaKey = s.CuentaKey
    JOIN gold.DimCliente cl  ON cl.IdCliente = c.IdCliente
    JOIN gold.DimSucursal su ON su.CodigoSucursal = c.CodigoSucursal
    JOIN gold.DimMoneda mo   ON mo.CodigoISO = c.CodigoMoneda
    CROSS APPLY (
        SELECT IIF(mo.EsBase = 1,
                   CAST(1 AS DECIMAL(18,4)),
                   (SELECT TOP (1) x.TipoCambioCRC
                    FROM silver.TipoCambio x
                    WHERE x.CodigoMoneda = mo.CodigoISO
                      AND x.Fecha <= s.Cierre
                    ORDER BY x.Fecha DESC)) AS TipoCambio
                ) tc;

    SET @Insertados = @@ROWCOUNT;
END

UPDATE etl.LoteCarga
SET Estado   = 'GOLD',
    FechaFin = SYSDATETIME()
WHERE LoteCargaId IN (SELECT LoteCargaId FROM #Lotes);

SELECT
    @Desde                                     AS RecalculadoDesde,
    @Hasta                                     AS RecalculadoHasta,
    @Borrados                                  AS SaldosBorrados,
    @Insertados                                AS SaldosInsertados,
    (SELECT COUNT(*) FROM gold.FactSaldoCuenta) AS TotalSaldos;
