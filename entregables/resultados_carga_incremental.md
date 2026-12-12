# Resultados: carga incremental

Antes: ejecutar `sql/11_simular_datos_nuevos.sql` y en el script 05 usar `@ArchivoTipoCambio = N'02_TipoCambio_actualizado.csv'`.

| Script | Indicador | Esperado | Obtenido |
|---|---|---|---|
| 05 | Marca de agua anterior → nueva | 5000 → 5009 | 5000 → 5009 |
| 05 | TransaccionesNuevas / TipoCambioNuevos | 9 / 60 | 9 / 60 |
| 06 | Transaccion leídas / válidas / excluidas | 9 / 7 / 2 | 9 / 7 / 2 |
| 06 | Cliente nuevas / actualizadas | 1 / 1 (201 nuevo; 25 completa correo y teléfono) | 1 / 1 |
| 06 | Cuenta y SaldoInicialCuenta nuevas | 1 y 1 (cuenta 100301) | 1 y 1 |
| 07 | DimCliente nuevas / actualizadas | 1 / 1 | 1 / 1 |
| 07 | DimCuenta y DimSaldoCuenta nuevas | 1 y 1 | 1 y 1 |
| 08 | MovimientosInsertados | 8 (total 5991) | 8 (total 5991) |
| 09 | Recalculado desde / hasta | 2025-12-01 / 2026-01-01 | 2025-12-01 / 2026-01-01 |
| 09 | Borrados / insertados / total | 600 / 601 / 3901 | 600 / 601 / 3901 |
| 10 | Pruebas de integridad | 11 OK | 11 OK |

Excluidas esperadas: `IdRegistroOrigen` 5007 (Monto nulo, cero o negativo) y 5008 con `IdTransaccion` 10 (IdTransaccion ya cargado).

Saldos para comprobar (script 10, consulta 6):

| Cuenta | Mes | Antes | Después |
|---|---|---|---|
| 100003 (CRC) | 2025-12 | -129,854.13 | -9,854.13 (llegó tarde el depósito 5006) |
| 100301 (USD) | 2026-01 | no existía | 850.00; cierre 556.01; 472,608.50 CRC |
| 100007 (USD) | 2026-01 | 92,972.88; cierre 551.69 | 92,872.88; cierre 556.01 |
| 100002 (CRC) | 2026-01 | 562,119.23 | 562,119.23 (5005 está pendiente) |

Capturas: `12_incremental_11.png`, `13_incremental_05.png`, `14_incremental_06.png`, `15_incremental_07_08.png`,
`16_incremental_09.png`, `17_incremental_10_integridad.png`, `18_incremental_10_saldos.png`.
