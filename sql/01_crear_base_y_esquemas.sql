/* =====================================================================
   01 - Base de datos BFN_Medallion, esquemas y tabla de lotes
   ---------------------------------------------------------------------
   Esquemas:
     etl     -> control de lotes
     bronze  -> copia fiel de las fuentes (Stage crudo)
     silver  -> datos validados y limpios (Stage validado)
     gold    -> modelo dimensional (Data Warehouse)
   ===================================================================== */
USE master;
GO

IF DB_ID('BFN_Medallion') IS NULL
    CREATE DATABASE BFN_Medallion;
GO

USE BFN_Medallion;
GO

IF SCHEMA_ID('etl')    IS NULL EXEC('CREATE SCHEMA etl');
IF SCHEMA_ID('bronze') IS NULL EXEC('CREATE SCHEMA bronze');
IF SCHEMA_ID('silver') IS NULL EXEC('CREATE SCHEMA silver');
IF SCHEMA_ID('gold')   IS NULL EXEC('CREATE SCHEMA gold');
GO

IF OBJECT_ID('etl.LoteCarga', 'U') IS NULL
CREATE TABLE etl.LoteCarga (
    LoteCargaId   INT IDENTITY(1,1) PRIMARY KEY,
    FechaInicio   DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    FechaFin      DATETIME2(0) NULL,
    Estado        VARCHAR(10)  NOT NULL DEFAULT 'BRONZE'
);
GO

SELECT name AS Esquema
FROM sys.schemas
WHERE name IN ('etl', 'bronze', 'silver', 'gold');
GO

/* Reinicio total (seleccionar y ejecutar solo si se quiere empezar de cero)
USE master;
ALTER DATABASE BFN_Medallion SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
DROP DATABASE BFN_Medallion;
*/
