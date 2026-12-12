-- 01. Base BFN_Medallion, esquemas y control de lotes
USE master;
GO
IF DB_ID('BFN_Medallion') IS NULL CREATE DATABASE BFN_Medallion;
GO
USE BFN_Medallion;
GO
IF SCHEMA_ID('etl')    IS NULL EXEC('CREATE SCHEMA etl');
IF SCHEMA_ID('bronze') IS NULL EXEC('CREATE SCHEMA bronze');
IF SCHEMA_ID('silver') IS NULL EXEC('CREATE SCHEMA silver');
IF SCHEMA_ID('gold')   IS NULL EXEC('CREATE SCHEMA gold');
GO
-- Un lote por ejecución del ETL 01. Estado: BRONZE -> SILVER -> GOLD
IF OBJECT_ID('etl.LoteCarga') IS NULL
CREATE TABLE etl.LoteCarga (
    LoteCargaId INT IDENTITY PRIMARY KEY,
    FechaInicio DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    FechaFin    DATETIME2(0) NULL,
    Estado      VARCHAR(10)  NOT NULL DEFAULT 'BRONZE'
);
GO
-- Reiniciar todo:
-- USE master; ALTER DATABASE BFN_Medallion SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE BFN_Medallion;
