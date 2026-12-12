-- 00. Restaurar BFN_Operacional (requiere SQL Server 2025). Ajustar rutas.
USE master;
GO
RESTORE DATABASE BFN_Operacional FROM DISK = N'C:\BFN\BFN_Operacional.bak'
WITH MOVE N'BFN_Operacional'     TO N'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\BFN_Operacional.mdf',
     MOVE N'BFN_Operacional_log' TO N'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\BFN_Operacional_log.ldf',
     REPLACE;
GO
-- Esperado: 200, 300, 4, 300, 5, 5000
SELECT (SELECT COUNT(*) FROM BFN_Operacional.dbo.Cliente)            AS Cliente,
       (SELECT COUNT(*) FROM BFN_Operacional.dbo.Cuenta)             AS Cuenta,
       (SELECT COUNT(*) FROM BFN_Operacional.dbo.Moneda)             AS Moneda,
       (SELECT COUNT(*) FROM BFN_Operacional.dbo.SaldoInicialCuenta) AS SaldoInicial,
       (SELECT COUNT(*) FROM BFN_Operacional.dbo.TipoTransaccion)    AS TipoTransaccion,
       (SELECT COUNT(*) FROM BFN_Operacional.dbo.Transaccion)        AS Transaccion;
