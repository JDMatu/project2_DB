# Resultados: carga inicial y re-ejecución

Completar **Obtenido** y guardar las capturas en `evidencias/`.

## Carga inicial (lote 1)

| Script | Indicador | Esperado | Obtenido |
|---|---|---|---|
| 05 | Marca de agua anterior → nueva | 0 → 5000 | 0 → 5000 |
| 05 | TransaccionesNuevas / TipoCambioNuevos | 5000 / 730 | 5000 / 730 |
| 05 | Clientes / Cuentas / Sucursales | 200 / 300 / 10 | 200 / 300 / 10 |
| 06 | Transaccion leídas / válidas / excluidas | 5000 / 4987 / 13 | 5000 / 4987 / 13 |
| 06 | Nuevas en silver: Cliente / Cuenta / TipoCambio | 200 / 300 / 730 | 200 / 300 / 730 |
| 07 | Nuevas: DimFecha / DimMoneda / DimTipoTransaccion / DimSucursal | 730 / 4 / 5 / 10 | 730 / 4 / 5 / 10 |
| 07 | Nuevas: DimCliente / DimCuenta / DimSaldoCuenta | 200 / 300 / 300 | 200 / 300 / 300 |
| 08 | MovimientosInsertados / pendientes | 5983 / 52 | 5983 / 52 |
| 09 | Recalculado desde / hasta / insertados | 2025-01-01 / 2026-01-01 / 3900 | 2025-01-01 / 2026-01-01 / 3900 |
| 10 | Pruebas de integridad | 11 OK | 11 OK |

Excluidas esperadas (script 06):

| IdRegistroOrigen | IdTransaccion | Regla |
|---|---|---|
| 2 | 1 | IdTransaccion duplicado en la carga |
| 100 | 100 | Cuenta origen nula o no existe |
| 101, 102 | 101, 102 | Monto nulo, cero o negativo |
| 103 | 103 | Fecha posterior a la fecha de registro |
| 104, 105 | 104, 105 | Fecha nula o con formato invalido |
| 106 | 106 | Tipo de transaccion nulo o no existe |
| 107 | 107 | Transferencia sin cuenta destino |
| 108 | 108 | Cuenta origen igual a destino |
| 109 | 109 | Sucursal nula o no existe |
| 110 | 110 | Moneda distinta a la de la cuenta |
| 111 | (nulo) | IdTransaccion nulo |

Capturas: `01_inicial_05.png`, `02_inicial_06_resumen.png`, `03_inicial_06_excluidas.png`, `04_inicial_07.png`,
`05_inicial_08.png`, `06_inicial_09.png`, `07_inicial_10_integridad.png`, `08_inicial_10_transferencia.png`.

## Re-ejecución sin cambios (lote 2)

| Script | Indicador | Esperado | Obtenido |
|---|---|---|---|
| 05 | TransaccionesNuevas / TipoCambioNuevos | 0 / 0 | 0 / 0 |
| 06 | Nuevas / actualizadas en todas las tablas | 0 / 0 | 0 / 0 |
| 07 | Nuevas / actualizadas en todas las dimensiones | 0 / 0 | 0 / 0 |
| 08 | MovimientosInsertados | 0 | 0 |
| 09 | Mensaje | "Nada nuevo: los saldos no cambian." | "Nada nuevo: los saldos no cambian." |
| 10 | FactTransaccion / FactSaldoCuenta | 5983 / 3900 | 5983 / 3900 |

Capturas: `09_reproceso_05.png`, `10_reproceso_08_09.png`, `11_reproceso_10.png`.
