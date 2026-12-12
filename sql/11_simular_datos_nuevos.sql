-- 11. Prueba incremental: agrega datos nuevos a BFN_Operacional (para volver al original, restaurar con el 00).
-- Luego: en el 05 usar 02_TipoCambio_actualizado.csv y ejecutar 05 a 10.
-- Esperado: 9 transacciones nuevas -> 7 válidas; excluidas 5007 (monto negativo) y IdTransaccion 10 (ya cargado).
USE BFN_Operacional;
GO

-- Cliente nuevo
INSERT INTO dbo.Cliente (
    IdCliente, Identificacion, Nombre, Apellido, Correo,
    Telefono, FechaNacimiento, FechaRegistro, Estado)
VALUES (
    201, '2-0201-0201', 'Mariana', 'Chaves', 'cliente201@correo-bfn.test',
    '80007437', '1999-05-10', '2026-01-02 09:00:00', 'A');

-- Cliente existente que completa sus datos
UPDATE dbo.Cliente
SET Correo   = 'cliente25@correo-bfn.test',
    Telefono = '80000925'
WHERE IdCliente = 25;

-- Cuenta nueva en USD y su saldo inicial
INSERT INTO dbo.Cuenta (
    IdCuenta, NumeroCuenta, IdCliente, CodigoSucursal,
    IdMoneda, TipoCuenta, FechaApertura, Estado)
VALUES (
    100301, 'BFN-0000000301', 201, 'AL-002',
    2, 'AHORRO', '2026-01-02', 'A');

INSERT INTO dbo.SaldoInicialCuenta (IdCuenta, FechaSaldoInicial, SaldoInicial, IdMoneda)
VALUES (100301, '2026-01-02', 500.00, 2);

-- Transacciones nuevas (IdRegistroOrigen se genera solo)
INSERT INTO dbo.Transaccion (
    IdTransaccion, IdCuentaOrigen, IdCuentaDestino, CodigoSucursal, IdTipoTransaccion, IdMoneda,
    FechaTransaccion, FechaRegistro, Monto, Descripcion, NumeroReferencia, Estado)
VALUES
 (5001, 100301, NULL,   'AL-002', 1, 2, '2026-01-05 10:00:00', '2026-01-05 10:05:00',    250.00, 'Depósito en cuenta',              'REF-BFN-00005001', 'A'),
 (5002, 100007, 100301, 'LI-002', 3, 2, '2026-01-06 11:00:00', '2026-01-06 11:05:00',    100.00, 'Transferencia entre cuentas BFN', 'REF-BFN-00005002', 'A'),
 (5003, 100001, NULL,   'SJ-001', 2, 1, '2026-01-07 09:30:00', '2026-01-07 09:35:00',  15000.00, 'Retiro de efectivo',              'REF-BFN-00005003', 'A'),
 (5004, 100009, NULL,   'SJ-003', 4, 3, '2026-01-08 14:20:00', '2026-01-08 14:25:00',     75.50, 'Pago de servicio',                'REF-BFN-00005004', 'A'),
 (5005, 100002, NULL,   'AL-001', 1, 1, '2026-01-10 08:15:00', '2026-01-10 08:20:00',  50000.00, 'Depósito en cuenta',              'REF-BFN-00005005', 'P'),  -- pendiente
 (5006, 100003, NULL,   'HE-001', 1, 1, '2025-12-20 10:00:00', '2026-01-10 16:00:00', 120000.00, 'Depósito en cuenta',              'REF-BFN-00005006', 'A'),  -- atrasada
 (5007, 100004, NULL,   'CA-001', 2, 1, '2026-01-11 10:00:00', '2026-01-11 10:05:00',   -500.00, 'Retiro de efectivo',              'REF-BFN-00005007', 'A'),  -- inválida
 (10,   100010, NULL,   'AL-002', 1, 1, '2026-01-11 15:00:00', '2026-01-11 15:05:00',   3000.00, 'Depósito en cuenta',              'REF-BFN-00005010', 'A'),  -- repetida
 (5008, 100004, NULL,   'CA-001', 5, 1, '2026-01-12 12:00:00', '2026-01-12 12:05:00',   2500.00, 'Comisión por servicio bancario',  'REF-BFN-00005008', 'A');
GO

SELECT IdRegistroOrigen, IdTransaccion, IdCuentaOrigen, IdCuentaDestino, FechaTransaccion, Monto, Estado
FROM dbo.Transaccion
WHERE IdRegistroOrigen > 5000
ORDER BY IdRegistroOrigen;
