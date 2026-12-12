/* =====================================================================
   00 - Restaurar la base operacional
   ===================================================================== */
USE master;
GO

-- Nombres lógicos de los archivos dentro del backup
RESTORE FILELISTONLY FROM DISK = N'C:\BFN\BFN_Operacional.bak';
GO

RESTORE DATABASE BFN_Operacional
FROM DISK = N'C:\BFN\BFN_Operacional.bak'
WITH MOVE N'BFN_Operacional'     TO N'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\BFN_Operacional.mdf',
     MOVE N'BFN_Operacional_log' TO N'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\BFN_Operacional_log.ldf',
     REPLACE, STATS = 10;
GO

SELECT 'Cliente' AS Tabla, COUNT(*) AS Filas FROM BFN_Operacional.dbo.Cliente
UNION ALL SELECT 'Cuenta', COUNT(*) FROM BFN_Operacional.dbo.Cuenta
UNION ALL SELECT 'Moneda', COUNT(*) FROM BFN_Operacional.dbo.Moneda
UNION ALL SELECT 'SaldoInicialCuenta', COUNT(*) FROM BFN_Operacional.dbo.SaldoInicialCuenta
UNION ALL SELECT 'TipoTransaccion', COUNT(*) FROM BFN_Operacional.dbo.TipoTransaccion
UNION ALL SELECT 'Transaccion', COUNT(*) FROM BFN_Operacional.dbo.Transaccion;
GO
