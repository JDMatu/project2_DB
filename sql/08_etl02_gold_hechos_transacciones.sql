-- 08. ETL 02: silver -> gold, FactTransaccion.
-- Un movimiento por cuenta: ORIGEN siempre; DESTINO solo en transferencias. CRC con el tipo de cambio del día.
USE BFN_Medallion;
SET NOCOUNT ON;

DROP TABLE IF EXISTS #Lotes;

SELECT LoteCargaId
INTO #Lotes
FROM etl.LoteCarga
WHERE Estado = 'SILVER';

IF NOT EXISTS (SELECT 1 FROM #Lotes)
BEGIN
    PRINT 'No hay lotes en SILVER.';
    RETURN;
END

INSERT INTO gold.FactTransaccion (
    IdTransaccion, IdRegistroOrigen, TipoMovimiento, FechaKey, CuentaKey,
    ClienteKey, SucursalKey, TipoTransaccionKey, MonedaKey, FechaHoraTransaccion,
    Naturaleza, Estado, MontoOriginal, TipoCambioCRC, MontoCRC,
    MontoNeto, MontoNetoCRC, NumeroReferencia, Descripcion, LoteCargaId)
SELECT
    t.IdTransaccion,
    t.IdRegistroOrigen,
    mv.TipoMovimiento,
    df.FechaKey,
    dc.CuentaKey,
    dcl.ClienteKey,
    ds.SucursalKey,
    dtt.TipoTransaccionKey,
    dm.MonedaKey,
    t.FechaTransaccion,
    mv.Naturaleza,
    t.Estado,
    t.Monto,
    tc.TipoCambio,
    ROUND(t.Monto * tc.TipoCambio, 2),
    IIF(mv.Naturaleza = 'C', 1, -1) * t.Monto,
    IIF(mv.Naturaleza = 'C', 1, -1) * ROUND(t.Monto * tc.TipoCambio, 2),
    t.NumeroReferencia,
    t.Descripcion,
    t.LoteCargaId
FROM silver.Transaccion t
JOIN silver.TipoTransaccion stt ON stt.IdTipoTransaccion = t.IdTipoTransaccion
CROSS APPLY (VALUES ('ORIGEN',  t.IdCuentaOrigen,  stt.NaturalezaOrigen),
                    ('DESTINO', t.IdCuentaDestino, stt.NaturalezaDestino)
            ) mv (TipoMovimiento, IdCuenta, Naturaleza)
JOIN gold.DimCuenta dc           ON dc.IdCuenta = mv.IdCuenta                 -- DESTINO nulo no cruza
JOIN gold.DimCliente dcl         ON dcl.IdCliente = dc.IdCliente              -- dueño de la cuenta del movimiento
JOIN gold.DimSucursal ds         ON ds.CodigoSucursal = t.CodigoSucursal
JOIN gold.DimTipoTransaccion dtt ON dtt.IdTipoTransaccion = t.IdTipoTransaccion
JOIN gold.DimMoneda dm           ON dm.IdMoneda = t.IdMoneda
JOIN gold.DimFecha df            ON df.Fecha = CAST(t.FechaTransaccion AS DATE)
CROSS APPLY (
    SELECT IIF(dm.EsBase = 1,
               CAST(1 AS DECIMAL(18,4)),
               (SELECT x.TipoCambioCRC
                FROM silver.TipoCambio x
                WHERE x.Fecha = CAST(t.FechaTransaccion AS DATE)
                  AND x.CodigoMoneda = dm.CodigoISO)) AS TipoCambio
            ) tc
WHERE t.LoteCargaId IN (SELECT LoteCargaId FROM #Lotes)
  AND NOT EXISTS (
      SELECT 1
      FROM gold.FactTransaccion f
      WHERE f.IdTransaccion = t.IdTransaccion
        AND f.TipoMovimiento = mv.TipoMovimiento);

SELECT @@ROWCOUNT AS MovimientosInsertados;

SELECT
    LoteCargaId,
    COUNT(DISTINCT IdTransaccion)              AS Transacciones,
    COUNT(*)                                   AS Movimientos,
    SUM(IIF(TipoMovimiento = 'DESTINO', 1, 0)) AS MovimientosDestino,
    SUM(IIF(Estado = 'P', 1, 0))               AS MovimientosPendientes
FROM gold.FactTransaccion
GROUP BY LoteCargaId
ORDER BY LoteCargaId;
