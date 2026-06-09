-- ============================================================
--  E-COMMERCE ANALYTICS — PHASE 1: DATA WAREHOUSE DESIGN
--  FINAL MERGED VERSION
--  = staging approach + BULK INSERT
--  + Proper SCD Type 2 logic
--  + Time Intelligence flags on Date dimension
--  + Correct columns matching actual CSV files
--  + Foreign Keys + Indexes + Analytical Views
--  Compatible: SQL Server 2016+
-- ============================================================


-- ============================================================
-- STEP 1: CREATE DATABASE
-- ============================================================


    CREATE DATABASE EcommerceFieldproject;
END
GO

USE EcommerceFieldproject;
GO


-- ============================================================
-- STEP 2: DROP EXISTING TABLES (safe re-run)
-- ============================================================

-- Drop fact tables first (they reference dimensions)
IF OBJECT_ID('dbo.Fact_Sales',       'U') IS NOT NULL DROP TABLE dbo.Fact_Sales;
IF OBJECT_ID('dbo.Fact_Inventory',   'U') IS NOT NULL DROP TABLE dbo.Fact_Inventory;
IF OBJECT_ID('dbo.Fact_Marketing',   'U') IS NOT NULL DROP TABLE dbo.Fact_Marketing;

-- Drop dimension tables
IF OBJECT_ID('dbo.Dim_Customer',     'U') IS NOT NULL DROP TABLE dbo.Dim_Customer;
IF OBJECT_ID('dbo.Dim_Product',      'U') IS NOT NULL DROP TABLE dbo.Dim_Product;
IF OBJECT_ID('dbo.Dim_Date',         'U') IS NOT NULL DROP TABLE dbo.Dim_Date;
IF OBJECT_ID('dbo.Dim_Delivery',     'U') IS NOT NULL DROP TABLE dbo.Dim_Delivery;

-- Drop staging tables
IF OBJECT_ID('dbo.Stg_Customers',    'U') IS NOT NULL DROP TABLE dbo.Stg_Customers;
IF OBJECT_ID('dbo.Stg_Products',     'U') IS NOT NULL DROP TABLE dbo.Stg_Products;
IF OBJECT_ID('dbo.Stg_Sales',        'U') IS NOT NULL DROP TABLE dbo.Stg_Sales;
IF OBJECT_ID('dbo.Stg_Date',         'U') IS NOT NULL DROP TABLE dbo.Stg_Date;
IF OBJECT_ID('dbo.Stg_Delivery',     'U') IS NOT NULL DROP TABLE dbo.Stg_Delivery;
IF OBJECT_ID('dbo.Stg_Inventory',    'U') IS NOT NULL DROP TABLE dbo.Stg_Inventory;
IF OBJECT_ID('dbo.Stg_Marketing',    'U') IS NOT NULL DROP TABLE dbo.Stg_Marketing;
GO


-- ============================================================
-- STEP 3: CREATE STAGING TABLES
-- (Friend's idea — load raw CSV first, then transform)
-- All columns VARCHAR so BULK INSERT never fails on type
-- ============================================================

CREATE TABLE dbo.Stg_Customers (
    Customer_Key        VARCHAR(50),
    Customer_ID         VARCHAR(50),
    Gender              VARCHAR(10),
    City                VARCHAR(100),
    Region              VARCHAR(50),
    Registration_Date   VARCHAR(50),
    Loyalty_Tier        VARCHAR(50),
    Is_Active           VARCHAR(10),
    Last_Purchase_Date  VARCHAR(50),
    CLV                 VARCHAR(50),
    Age_Band            VARCHAR(20)
);

CREATE TABLE dbo.Stg_Products (
    Product_Key         VARCHAR(50),
    Product_ID          VARCHAR(50),
    Category            VARCHAR(100),
    Subcategory         VARCHAR(100),
    Brand               VARCHAR(100),
    Unit_Price          VARCHAR(50),
    Cost_Price          VARCHAR(50),
    Stock_Status        VARCHAR(50),
    Launch_Date         VARCHAR(50)
);

CREATE TABLE dbo.Stg_Sales (
    Sales_Key           VARCHAR(50),
    Order_ID            VARCHAR(50),
    Order_Date          VARCHAR(50),
    Date_Key            VARCHAR(50),
    Customer_Key        VARCHAR(50),
    Product_Key         VARCHAR(50),
    Quantity            VARCHAR(50),
    Unit_Price          VARCHAR(50),
    Sales_Amount        VARCHAR(50),
    Discount_Amount     VARCHAR(50),
    Net_Amount          VARCHAR(50),
    Payment_Type        VARCHAR(50),
    Channel             VARCHAR(50),
    Return_Flag         VARCHAR(10),
    Delivery_ID         VARCHAR(50),    
    Order_Month         VARCHAR(20)
);

CREATE TABLE dbo.Stg_Date (
    Date_Key            VARCHAR(50),
    Full_Date           VARCHAR(50),
    Year                VARCHAR(10),
    Quarter             VARCHAR(10),
    Month               VARCHAR(10),
    Month_Name          VARCHAR(20),
    Day                 VARCHAR(10),
    DayOfWeek           VARCHAR(20)
);

CREATE TABLE dbo.Stg_Delivery (
    Delivery_ID         VARCHAR(50),
    Order_ID            VARCHAR(50),
    Partner_Name        VARCHAR(100),
    Dispatch_Date       VARCHAR(50),
    Delivery_Date       VARCHAR(50),
    SLA_Target_Days     VARCHAR(10),
    Actual_Delivery_Days VARCHAR(10),
    On_Time_Flag        VARCHAR(10),
    Delivery_Status     VARCHAR(50)
);

CREATE TABLE dbo.Stg_Inventory (
    Inventory_ID        VARCHAR(50),
    Product_Key         VARCHAR(50),
    Warehouse_ID        VARCHAR(50),
    Stock_Date          VARCHAR(50),
    Opening_Stock       VARCHAR(50),
    Closing_Stock       VARCHAR(50),
    Reorder_Level       VARCHAR(50),
    Stockout_Flag       VARCHAR(10)
);

CREATE TABLE dbo.Stg_Marketing (
    Campaign_ID         VARCHAR(50),
    Start_Date          VARCHAR(50),
    End_Date            VARCHAR(50),
    Channel             VARCHAR(100),
    Audience_Size       VARCHAR(50),
    Conversions         VARCHAR(50),
    Spend_Amount        VARCHAR(50),
    Revenue_Generated   VARCHAR(50),
    CAC                 VARCHAR(50)
);
GO


-- ============================================================
-- STEP 4: BULK INSERT — Load CSVs into Staging

-- ============================================================

BULK INSERT dbo.Stg_Customers
FROM 'C:\Users\abhis\OneDrive\Desktop\Module 15_ Project 2\Customer.csv'
WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', TABLOCK);

BULK INSERT dbo.Stg_Products
FROM 'C:\Users\abhis\OneDrive\Desktop\Module 15_ Project 2\Product.csv'
WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', TABLOCK);

BULK INSERT dbo.Stg_Sales
FROM 'C:\Users\abhis\OneDrive\Desktop\Module 15_ Project 2\Sales.csv'
WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', TABLOCK);

BULK INSERT dbo.Stg_Date
FROM 'C:\Users\abhis\OneDrive\Desktop\Module 15_ Project 2\Date.csv'
WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', TABLOCK);

BULK INSERT dbo.Stg_Delivery
FROM 'C:\Users\abhis\OneDrive\Desktop\Module 15_ Project 2\Delivery.csv'
WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', TABLOCK);

BULK INSERT dbo.Stg_Inventory
FROM 'C:\Users\abhis\OneDrive\Desktop\Module 15_ Project 2\Inventory.csv'
WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', TABLOCK);

BULK INSERT dbo.Stg_Marketing
FROM 'C:\Users\abhis\OneDrive\Desktop\Module 15_ Project 2\Marketing.csv'
WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', TABLOCK);
GO

-- Quick staging row count check
SELECT COUNT(*) AS Customer_Count  FROM dbo.Stg_Customers;
SELECT COUNT(*) AS Product_Count   FROM dbo.Stg_Products;
SELECT COUNT(*) AS Sales_Count     FROM dbo.Stg_Sales;
SELECT COUNT(*) AS Date_Count      FROM dbo.Stg_Date;
SELECT COUNT(*) AS Delivery_Count  FROM dbo.Stg_Delivery;
SELECT COUNT(*) AS Inventory_Count FROM dbo.Stg_Inventory;
SELECT COUNT(*) AS Marketing_Count FROM dbo.Stg_Marketing;
GO


-- ============================================================
-- STEP 5: CREATE DIMENSION TABLES
-- ============================================================

-- ----------------------------------------------------------
-- 5A: DIM_DATE — with full Time Intelligence flags
--     we add the flags needed
--      for Power BI and Phase 3 SQL analytics)
-- ----------------------------------------------------------
CREATE TABLE dbo.Dim_Date (
    Date_SK             INT             NOT NULL IDENTITY(1,1),  -- surrogate key

    -- Basic columns (same as friend's code)
    Date_Key            INT             NOT NULL,   -- YYYYMMDD integer
    Full_Date           DATE            NOT NULL,
    [Year]              INT             NOT NULL,
    Quarter             INT             NOT NULL,
    Quarter_Name        CHAR(2)         NOT NULL,   -- Q1, Q2, Q3, Q4
    [Month]             INT             NOT NULL,
    Month_Name          VARCHAR(20)     NOT NULL,
    Month_Year          VARCHAR(10)     NOT NULL,   -- Jan-2025 (for chart labels)
    [Day]               INT             NOT NULL,
    DayOfWeek           VARCHAR(20)     NOT NULL,

    -- TIME INTELLIGENCE FLAGS (missing from friend's code)
    Is_Weekend          BIT             NOT NULL DEFAULT 0,
    Is_WeekDay          BIT             NOT NULL DEFAULT 1,
    Is_Month_Start      BIT             NOT NULL DEFAULT 0,
    Is_Month_End        BIT             NOT NULL DEFAULT 0,
    Is_Quarter_Start    BIT             NOT NULL DEFAULT 0,
    Is_Quarter_End      BIT             NOT NULL DEFAULT 0,
    Is_Year_Start       BIT             NOT NULL DEFAULT 0,
    Is_Year_End         BIT             NOT NULL DEFAULT 0,

    -- Fiscal Year (April start = common in India)
    Fiscal_Year         INT             NOT NULL,
    Fiscal_Quarter      INT             NOT NULL,
    Fiscal_Month        INT             NOT NULL,

    CONSTRAINT PK_Dim_Date PRIMARY KEY CLUSTERED (Date_SK),
    CONSTRAINT UQ_Dim_Date_Key UNIQUE (Date_Key)
);
GO

-- ----------------------------------------------------------
-- 5B: DIM_CUSTOMER — SCD Type 2
--     — fixed to match actual CSV)
-- ----------------------------------------------------------
CREATE TABLE dbo.Dim_Customer (
    -- Surrogate key (warehouse-generated — used in Fact table)
    Customer_SK         INT             NOT NULL IDENTITY(1,1),

    -- Natural / business key (from CSV)
    Customer_Key        INT             NOT NULL,
    Customer_ID         VARCHAR(50)     NOT NULL,

    -- Actual CSV columns (friend had Customer_Name, State, Country
    --                      which do NOT exist in the CSV)
    Gender              CHAR(1)         NULL,
    City                VARCHAR(100)    NULL,
    Region              VARCHAR(50)     NULL,
    Loyalty_Tier        VARCHAR(50)     NULL,   -- Bronze / Silver / Gold / Platinum
    Is_Active           BIT             NOT NULL DEFAULT 1,
    Age_Band            VARCHAR(20)     NULL,

    -- Type 1 (overwrite) — non-tracked fast-changing metrics
    CLV                 DECIMAL(12,2)   NULL,
    Registration_Date   DATE            NULL,
    Last_Purchase_Date  DATE            NULL,

    -- SCD TYPE 2 COLUMNS (friend had these but no logic)
    Start_Date          DATE            NOT NULL,
    End_Date            DATE            NULL,    -- NULL = currently active row
    Is_Current          BIT             NOT NULL DEFAULT 1,

    -- Audit
    Created_Date        DATETIME2(0)    NOT NULL DEFAULT SYSDATETIME(),
    Modified_Date       DATETIME2(0)    NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT PK_Dim_Customer PRIMARY KEY CLUSTERED (Customer_SK)
);

CREATE NONCLUSTERED INDEX IX_DimCustomer_CustomerID
    ON dbo.Dim_Customer (Customer_ID, Is_Current)
    INCLUDE (Customer_SK, Loyalty_Tier, Region);
GO

-- ----------------------------------------------------------
-- 5C: DIM_PRODUCT
-- ----------------------------------------------------------
CREATE TABLE dbo.Dim_Product (
    Product_SK          INT             NOT NULL IDENTITY(1,1),

    Product_Key         INT             NOT NULL,
    Product_ID          VARCHAR(50)     NOT NULL,
    Category            VARCHAR(100)    NULL,
    Subcategory         VARCHAR(100)    NULL,
    Brand               VARCHAR(100)    NULL,
    Unit_Price          DECIMAL(12,2)   NULL,
    Cost_Price          DECIMAL(12,2)   NULL,

    -- Computed column — auto-calculates gross margin
    Gross_Margin_Pct    AS (
        CASE WHEN Unit_Price > 0
             THEN ROUND((Unit_Price - Cost_Price) / Unit_Price * 100, 2)
             ELSE NULL
        END
    ),

    Stock_Status        VARCHAR(50)     NULL,
    Launch_Date         DATE            NULL,

    Created_Date        DATETIME2(0)    NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT PK_Dim_Product PRIMARY KEY CLUSTERED (Product_SK)
);

CREATE NONCLUSTERED INDEX IX_DimProduct_ProductKey
    ON dbo.Dim_Product (Product_Key)
    INCLUDE (Product_SK, Category, Brand);
GO

-- ----------------------------------------------------------
-- 5D: DIM_DELIVERY
--      Actual_Delivery_Days, On_Time_Flag — all needed for
--      Phase 3 delivery delay analysis)
-- ----------------------------------------------------------
CREATE TABLE dbo.Dim_Delivery (
    Delivery_SK             INT             NOT NULL IDENTITY(1,1),

    Delivery_ID             VARCHAR(50)     NOT NULL,   -- DEL00000001 format
    Order_ID                VARCHAR(50)     NOT NULL,
    Partner_Name            VARCHAR(100)    NULL,
    Dispatch_Date           DATE            NULL,
    Delivery_Date           DATE            NULL,
    SLA_Target_Days         INT             NULL,
    Actual_Delivery_Days    DECIMAL(5,1)    NULL,
    On_Time_Flag            BIT             NULL,
    Delivery_Status         VARCHAR(50)     NULL,

    -- Computed column — how many days late
    Delay_Days              AS (
        CASE WHEN Actual_Delivery_Days > SLA_Target_Days
             THEN Actual_Delivery_Days - SLA_Target_Days
             ELSE 0
        END
    ),

    Created_Date            DATETIME2(0)    NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT PK_Dim_Delivery PRIMARY KEY CLUSTERED (Delivery_SK)
);

CREATE NONCLUSTERED INDEX IX_DimDelivery_DeliveryID
    ON dbo.Dim_Delivery (Delivery_ID)
    INCLUDE (Delivery_SK, Order_ID, On_Time_Flag);
GO


-- ============================================================
-- STEP 6: CREATE FACT TABLES
-- (Friend made Inventory & Marketing as Dimensions — WRONG.
--  They have measurable numeric data so they are FACTS.)
-- ============================================================

-- ----------------------------------------------------------
-- 6A: FACT_SALES — Central fact table (grain: one order line)
-- ----------------------------------------------------------
CREATE TABLE dbo.Fact_Sales (
    Sales_SK            BIGINT          NOT NULL IDENTITY(1,1),

    -- Natural key
    Sales_Key           INT             NOT NULL,
    Order_ID            VARCHAR(50)     NOT NULL,

    -- Foreign keys to dimensions
    Date_Key            INT             NOT NULL,
    Customer_SK         INT             NOT NULL,
    Product_SK          INT             NOT NULL,
    Delivery_SK         INT             NULL,

    -- Degenerate dimensions
    Payment_Type        VARCHAR(50)     NULL,
    Channel             VARCHAR(50)     NULL,
    Order_Month         VARCHAR(20)     NULL,

    -- Measures
    Quantity            INT             NOT NULL DEFAULT 1,
    Unit_Price          DECIMAL(12,2)   NOT NULL,
    Sales_Amount        DECIMAL(14,2)   NOT NULL,
    Discount_Amount     DECIMAL(12,2)   NOT NULL DEFAULT 0,
    Net_Amount          DECIMAL(14,2)   NOT NULL,

    -- Status flags
    Return_Flag         BIT             NOT NULL DEFAULT 0,

    -- Audit
    Created_Date        DATETIME2(0)    NOT NULL DEFAULT SYSDATETIME(),

    -- Primary key
    CONSTRAINT PK_Fact_Sales    PRIMARY KEY CLUSTERED (Sales_SK),

    -- Foreign key constraints (missing from friend's code)
    CONSTRAINT FK_FS_Date       FOREIGN KEY (Date_Key)     REFERENCES dbo.Dim_Date     (Date_Key),
    CONSTRAINT FK_FS_Customer   FOREIGN KEY (Customer_SK)  REFERENCES dbo.Dim_Customer (Customer_SK),
    CONSTRAINT FK_FS_Product    FOREIGN KEY (Product_SK)   REFERENCES dbo.Dim_Product  (Product_SK),
    CONSTRAINT FK_FS_Delivery   FOREIGN KEY (Delivery_SK)  REFERENCES dbo.Dim_Delivery (Delivery_SK)
);

-- Performance indexes for common analytical queries
CREATE NONCLUSTERED INDEX IX_FactSales_DateKey
    ON dbo.Fact_Sales (Date_Key)
    INCLUDE (Net_Amount, Quantity, Customer_SK);

CREATE NONCLUSTERED INDEX IX_FactSales_CustomerSK
    ON dbo.Fact_Sales (Customer_SK)
    INCLUDE (Net_Amount, Return_Flag, Order_ID);

CREATE NONCLUSTERED INDEX IX_FactSales_ProductSK
    ON dbo.Fact_Sales (Product_SK)
    INCLUDE (Net_Amount, Quantity, Discount_Amount);
GO

-- ----------------------------------------------------------
-- 6B: FACT_INVENTORY
--     
-- ----------------------------------------------------------
CREATE TABLE dbo.Fact_Inventory (
    Inventory_SK        BIGINT          NOT NULL IDENTITY(1,1),

    -- Natural key
    Inventory_ID        INT             NOT NULL,

    -- Foreign keys
    Product_SK          INT             NOT NULL,
    Date_Key            INT             NOT NULL,

    -- Degenerate dimension
    Warehouse_ID        VARCHAR(50)     NOT NULL,

    -- Measures
    Opening_Stock       INT             NOT NULL DEFAULT 0,
    Closing_Stock       INT             NOT NULL DEFAULT 0,
    Reorder_Level       INT             NOT NULL DEFAULT 0,
    Stockout_Flag       BIT             NOT NULL DEFAULT 0,

    -- Computed
    Stock_Variance      AS (Closing_Stock - Opening_Stock),

    Created_Date        DATETIME2(0)    NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT PK_Fact_Inventory PRIMARY KEY CLUSTERED (Inventory_SK),
    CONSTRAINT FK_FI_Product     FOREIGN KEY (Product_SK) REFERENCES dbo.Dim_Product (Product_SK),
    CONSTRAINT FK_FI_Date        FOREIGN KEY (Date_Key)   REFERENCES dbo.Dim_Date    (Date_Key)
);

CREATE NONCLUSTERED INDEX IX_FactInventory_Product
    ON dbo.Fact_Inventory (Product_SK, Date_Key)
    INCLUDE (Closing_Stock, Reorder_Level, Stockout_Flag);
GO

-- ----------------------------------------------------------
-- 6C: FACT_MARKETING
--     
-- ----------------------------------------------------------
CREATE TABLE dbo.Fact_Marketing (
    Marketing_SK        INT             NOT NULL IDENTITY(1,1),

    -- Natural key
    Campaign_ID         VARCHAR(50)     NOT NULL,

    -- Foreign keys to date
    Start_Date_Key      INT             NOT NULL,
    End_Date_Key        INT             NOT NULL,

    -- Degenerate dimension
    Channel             VARCHAR(100)    NULL,

    -- Measures
    Audience_Size       INT             NULL,
    Conversions         INT             NULL,
    Spend_Amount        DECIMAL(14,2)   NULL,
    Revenue_Generated   DECIMAL(16,2)   NULL,
    CAC                 DECIMAL(10,2)   NULL,

    -- Computed columns — auto-calculated KPIs
    Conversion_Rate_Pct AS (
        CASE WHEN Audience_Size > 0
             THEN ROUND(CAST(Conversions AS FLOAT) / Audience_Size * 100, 4)
             ELSE NULL END
    ),
    ROI_Pct             AS (
        CASE WHEN Spend_Amount > 0
             THEN ROUND((Revenue_Generated - Spend_Amount) / Spend_Amount * 100, 2)
             ELSE NULL END
    ),

    Created_Date        DATETIME2(0)    NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT PK_Fact_Marketing    PRIMARY KEY CLUSTERED (Marketing_SK),
    CONSTRAINT FK_FM_StartDate      FOREIGN KEY (Start_Date_Key) REFERENCES dbo.Dim_Date (Date_Key),
    CONSTRAINT FK_FM_EndDate        FOREIGN KEY (End_Date_Key)   REFERENCES dbo.Dim_Date (Date_Key)
);
GO


-- ============================================================
-- STEP 7: POPULATE DIM_DATE FROM STAGING
--         + Compute all Time Intelligence flags
--         
--          we compute the extra flags here)
-- ============================================================

INSERT INTO dbo.Dim_Date (
    Date_Key, Full_Date, [Year], Quarter, Quarter_Name,
    [Month], Month_Name, Month_Year, [Day], DayOfWeek,
    Is_Weekend, Is_WeekDay,
    Is_Month_Start, Is_Month_End,
    Is_Quarter_Start, Is_Quarter_End,
    Is_Year_Start, Is_Year_End,
    Fiscal_Year, Fiscal_Quarter, Fiscal_Month
)
SELECT
    TRY_CAST(s.Date_Key   AS INT)           AS Date_Key,
    TRY_CONVERT(DATE, s.Full_Date)          AS Full_Date,
    TRY_CAST(s.Year       AS INT)           AS [Year],
    TRY_CAST(s.Quarter    AS INT)           AS Quarter,

    -- Quarter name (Q1, Q2, Q3, Q4)
    'Q' + s.Quarter                         AS Quarter_Name,

    TRY_CAST(s.Month      AS INT)           AS [Month],
    s.Month_Name,

    -- Month-Year label for Power BI charts e.g. "Jan-2025"
    LEFT(s.Month_Name, 3) + '-' + s.Year   AS Month_Year,

    TRY_CAST(s.Day        AS INT)           AS [Day],
    s.DayOfWeek,

    -- Weekend flag
    CASE WHEN s.DayOfWeek IN ('Saturday','Sunday') THEN 1 ELSE 0 END  AS Is_Weekend,
    CASE WHEN s.DayOfWeek IN ('Saturday','Sunday') THEN 0 ELSE 1 END  AS Is_WeekDay,

    -- Month start / end
    CASE WHEN TRY_CAST(s.Day AS INT) = 1                                         THEN 1 ELSE 0 END AS Is_Month_Start,
    CASE WHEN TRY_CONVERT(DATE,s.Full_Date) = EOMONTH(TRY_CONVERT(DATE,s.Full_Date)) THEN 1 ELSE 0 END AS Is_Month_End,

    -- Quarter start / end
    CASE WHEN TRY_CAST(s.Day AS INT) = 1
          AND TRY_CAST(s.Month AS INT) IN (1,4,7,10)                             THEN 1 ELSE 0 END AS Is_Quarter_Start,
    CASE WHEN TRY_CONVERT(DATE,s.Full_Date) = EOMONTH(TRY_CONVERT(DATE,s.Full_Date))
          AND TRY_CAST(s.Month AS INT) IN (3,6,9,12)                             THEN 1 ELSE 0 END AS Is_Quarter_End,

    -- Year start / end
    CASE WHEN TRY_CAST(s.Month AS INT) = 1  AND TRY_CAST(s.Day AS INT) = 1      THEN 1 ELSE 0 END AS Is_Year_Start,
    CASE WHEN TRY_CAST(s.Month AS INT) = 12 AND TRY_CAST(s.Day AS INT) = 31     THEN 1 ELSE 0 END AS Is_Year_End,

    -- Fiscal Year (April start — common in India)
    -- Apr 2025 to Mar 2026 = FY 2026
    CASE WHEN TRY_CAST(s.Month AS INT) >= 4
         THEN TRY_CAST(s.Year AS INT) + 1
         ELSE TRY_CAST(s.Year AS INT) END                                        AS Fiscal_Year,

    -- Fiscal Quarter
    CASE WHEN TRY_CAST(s.Month AS INT) IN (4,5,6)    THEN 1
         WHEN TRY_CAST(s.Month AS INT) IN (7,8,9)    THEN 2
         WHEN TRY_CAST(s.Month AS INT) IN (10,11,12) THEN 3
         ELSE 4 END                                                               AS Fiscal_Quarter,

    -- Fiscal Month (April = 1)
    CASE WHEN TRY_CAST(s.Month AS INT) >= 4
         THEN TRY_CAST(s.Month AS INT) - 3
         ELSE TRY_CAST(s.Month AS INT) + 9 END                                   AS Fiscal_Month

FROM dbo.Stg_Date s;
GO


-- ============================================================
-- STEP 8: POPULATE DIM_PRODUCT
-- ============================================================

INSERT INTO dbo.Dim_Product (
    Product_Key, Product_ID, Category, Subcategory,
    Brand, Unit_Price, Cost_Price, Stock_Status, Launch_Date
)
SELECT
    TRY_CAST(Product_Key  AS INT),
    Product_ID,
    Category,
    Subcategory,
    Brand,
    TRY_CAST(Unit_Price   AS DECIMAL(12,2)),
    TRY_CAST(Cost_Price   AS DECIMAL(12,2)),
    Stock_Status,
    TRY_CONVERT(DATE, Launch_Date)
FROM dbo.Stg_Products;
GO


-- ============================================================
-- STEP 9: POPULATE DIM_DELIVERY
-- ============================================================

INSERT INTO dbo.Dim_Delivery (
    Delivery_ID, Order_ID, Partner_Name,
    Dispatch_Date, Delivery_Date,
    SLA_Target_Days, Actual_Delivery_Days,
    On_Time_Flag, Delivery_Status
)
SELECT
    Delivery_ID,
    Order_ID,
    Partner_Name,
    TRY_CONVERT(DATE, Dispatch_Date),
    TRY_CONVERT(DATE, Delivery_Date),
    TRY_CAST(SLA_Target_Days      AS INT),
    TRY_CAST(Actual_Delivery_Days AS DECIMAL(5,1)),
    TRY_CAST(On_Time_Flag         AS BIT),
    Delivery_Status
FROM dbo.Stg_Delivery;
GO


-- ============================================================
-- STEP 10: POPULATE DIM_CUSTOMER (initial load)
--          SCD Type 2 — first-time insert sets Is_Current = 1
-- ============================================================

INSERT INTO dbo.Dim_Customer (
    Customer_Key, Customer_ID, Gender, City, Region,
    Loyalty_Tier, Is_Active, Age_Band,
    CLV, Registration_Date, Last_Purchase_Date,
    Start_Date, End_Date, Is_Current
)
SELECT
    TRY_CAST(Customer_Key    AS INT),
    Customer_ID,
    Gender,
    City,
    Region,
    Loyalty_Tier,
    TRY_CAST(Is_Active       AS BIT),
    Age_Band,
    TRY_CAST(CLV             AS DECIMAL(12,2)),
    TRY_CONVERT(DATE, Registration_Date),
    TRY_CONVERT(DATE, Last_Purchase_Date),
    CAST(GETDATE() AS DATE),   -- Start_Date
    NULL,                      -- End_Date NULL = currently active
    1                          -- Is_Current = 1
FROM dbo.Stg_Customers;
GO


-- ============================================================
-- STEP 11: POPULATE FACT_SALES
--          Join to dimension surrogate keys
-- ============================================================

INSERT INTO dbo.Fact_Sales (
    Sales_Key, Order_ID,
    Date_Key, Customer_SK, Product_SK, Delivery_SK,
    Payment_Type, Channel, Order_Month,
    Quantity, Unit_Price, Sales_Amount,
    Discount_Amount, Net_Amount, Return_Flag
)
SELECT
    TRY_CAST(s.Sales_Key        AS INT),
    s.Order_ID,

    -- Date key (integer YYYYMMDD — direct match)
    TRY_CAST(s.Date_Key         AS INT),

    -- Customer surrogate key (lookup current row)
    c.Customer_SK,

    -- Product surrogate key
    p.Product_SK,

    -- Delivery surrogate key (Delivery_ID is VARCHAR like DEL00000001)
    d.Delivery_SK,

    s.Payment_Type,
    s.Channel,
    s.Order_Month,

    TRY_CAST(s.Quantity         AS INT),
    TRY_CAST(s.Unit_Price       AS DECIMAL(12,2)),
    TRY_CAST(s.Sales_Amount     AS DECIMAL(14,2)),
    TRY_CAST(s.Discount_Amount  AS DECIMAL(12,2)),
    TRY_CAST(s.Net_Amount       AS DECIMAL(14,2)),
    TRY_CAST(s.Return_Flag      AS BIT)

FROM dbo.Stg_Sales s

-- Join to Customer dimension (only current row)
JOIN dbo.Dim_Customer c
    ON  TRY_CAST(s.Customer_Key AS INT) = c.Customer_Key
    AND c.Is_Current = 1

-- Join to Product dimension
JOIN dbo.Dim_Product p
    ON  TRY_CAST(s.Product_Key AS INT) = p.Product_Key

-- Left join Delivery (some orders may not have delivery yet)
LEFT JOIN dbo.Dim_Delivery d
    ON  s.Delivery_ID = d.Delivery_ID;
GO


-- ============================================================
-- STEP 12: POPULATE FACT_INVENTORY
-- ============================================================

INSERT INTO dbo.Fact_Inventory (
    Inventory_ID, Product_SK, Date_Key, Warehouse_ID,
    Opening_Stock, Closing_Stock, Reorder_Level, Stockout_Flag
)
SELECT
    TRY_CAST(i.Inventory_ID   AS INT),
    p.Product_SK,
    -- Convert Stock_Date (2025-01-01) to Date_Key integer (20250101)
    TRY_CAST(REPLACE(i.Stock_Date, '-', '') AS INT),
    i.Warehouse_ID,
    TRY_CAST(i.Opening_Stock  AS INT),
    TRY_CAST(i.Closing_Stock  AS INT),
    TRY_CAST(i.Reorder_Level  AS INT),
    TRY_CAST(i.Stockout_Flag  AS BIT)
FROM dbo.Stg_Inventory i
JOIN dbo.Dim_Product p ON TRY_CAST(i.Product_Key AS INT) = p.Product_Key;
GO


-- ============================================================
-- STEP 13: POPULATE FACT_MARKETING
-- ============================================================

INSERT INTO dbo.Fact_Marketing (
    Campaign_ID, Start_Date_Key, End_Date_Key,
    Channel, Audience_Size, Conversions,
    Spend_Amount, Revenue_Generated, CAC
)
SELECT
    m.Campaign_ID,
    TRY_CAST(REPLACE(m.Start_Date, '-', '') AS INT),
    TRY_CAST(REPLACE(m.End_Date, '-', '') AS INT),
    m.Channel,
    TRY_CAST(m.Audience_Size AS INT),
    TRY_CAST(m.Conversions AS INT),
    TRY_CAST(m.Spend_Amount AS DECIMAL(14,2)),
    TRY_CAST(m.Revenue_Generated AS DECIMAL(16,2)),
    TRY_CAST(m.CAC AS DECIMAL(10,2))
FROM dbo.Stg_Marketing m
INNER JOIN dbo.Dim_Date ds
    ON TRY_CAST(REPLACE(m.Start_Date, '-', '') AS INT) = ds.Date_Key
INNER JOIN dbo.Dim_Date de
    ON TRY_CAST(REPLACE(m.End_Date, '-', '') AS INT) = de.Date_Key;
GO


-- ============================================================
-- STEP 14: SCD TYPE 2 — STORED PROCEDURE
--          This is what makes SCD Type 2 actually work.
--          Run this procedure every time new customer data arrives.
--
--          What it does:
--          1. Finds customers whose tracked columns have changed
--          2. Expires old rows (sets End_Date, Is_Current = 0)
--          3. Inserts new rows with updated values
--          4. Updates Type-1 columns (CLV, Last_Purchase_Date)
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_SCD2_Load_Customer
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Today DATE = CAST(GETDATE() AS DATE);

    -- STEP A: Expire rows where tracked attributes have changed
    UPDATE dc
    SET
        dc.End_Date       = DATEADD(DAY, -1, @Today),
        dc.Is_Current     = 0,
        dc.Modified_Date  = SYSDATETIME()
    FROM dbo.Dim_Customer dc
    JOIN dbo.Stg_Customers sc
        ON  TRY_CAST(sc.Customer_Key AS INT) = dc.Customer_Key
        AND dc.Is_Current = 1
    WHERE
        -- Detect changes in tracked columns
        ISNULL(dc.Loyalty_Tier, '') <> ISNULL(sc.Loyalty_Tier, '')
     OR ISNULL(dc.Region,       '') <> ISNULL(sc.Region,       '')
     OR ISNULL(dc.City,         '') <> ISNULL(sc.City,         '')
     OR dc.Is_Active               <> TRY_CAST(sc.Is_Active AS BIT);

    -- STEP B: Insert new rows for changed customers
    --         AND brand-new customers not yet in dimension
    INSERT INTO dbo.Dim_Customer (
        Customer_Key, Customer_ID, Gender, City, Region,
        Loyalty_Tier, Is_Active, Age_Band,
        CLV, Registration_Date, Last_Purchase_Date,
        Start_Date, End_Date, Is_Current
    )
    SELECT
        TRY_CAST(sc.Customer_Key    AS INT),
        sc.Customer_ID,
        sc.Gender,
        sc.City,
        sc.Region,
        sc.Loyalty_Tier,
        TRY_CAST(sc.Is_Active       AS BIT),
        sc.Age_Band,
        TRY_CAST(sc.CLV             AS DECIMAL(12,2)),
        TRY_CONVERT(DATE, sc.Registration_Date),
        TRY_CONVERT(DATE, sc.Last_Purchase_Date),
        @Today,    -- Start_Date = today
        NULL,      -- End_Date = NULL (active)
        1          -- Is_Current = 1
    FROM dbo.Stg_Customers sc
    WHERE NOT EXISTS (
        SELECT 1
        FROM   dbo.Dim_Customer dc
        WHERE  dc.Customer_Key = TRY_CAST(sc.Customer_Key AS INT)
          AND  dc.Is_Current   = 1
    );

    -- STEP C: Type-1 override — update CLV and Last Purchase
    --         on current rows (these don't need history)
    UPDATE dc
    SET
        dc.CLV                = TRY_CAST(sc.CLV AS DECIMAL(12,2)),
        dc.Last_Purchase_Date = TRY_CONVERT(DATE, sc.Last_Purchase_Date),
        dc.Modified_Date      = SYSDATETIME()
    FROM dbo.Dim_Customer dc
    JOIN dbo.Stg_Customers sc
        ON  TRY_CAST(sc.Customer_Key AS INT) = dc.Customer_Key
        AND dc.Is_Current = 1;

    PRINT 'SCD Type 2 load completed for Dim_Customer.';
END;
GO


-- ============================================================
-- STEP 15: ANALYTICAL VIEWS
--          (Ready for Phase 3 SQL + Phase 4 Power BI)
-- ============================================================

-- Monthly Revenue Summary
CREATE OR ALTER VIEW dbo.vw_Monthly_Revenue AS
SELECT
    d.[Year],
    d.Quarter_Name,
    d.[Month],
    d.Month_Name,
    d.Month_Year,
    COUNT(DISTINCT f.Order_ID)                          AS Total_Orders,
    SUM(f.Quantity)                                     AS Total_Units,
    SUM(f.Sales_Amount)                                 AS Gross_Revenue,
    SUM(f.Discount_Amount)                              AS Total_Discount,
    SUM(f.Net_Amount)                                   AS Net_Revenue,
    COUNT(CASE WHEN f.Return_Flag = 1 THEN 1 END)       AS Total_Returns
FROM dbo.Fact_Sales f
JOIN dbo.Dim_Date   d ON f.Date_Key = d.Date_Key
GROUP BY d.[Year], d.Quarter_Name, d.[Month], d.Month_Name, d.Month_Year;
GO

-- Customer 360 View (current row only — Is_Current = 1)
CREATE OR ALTER VIEW dbo.vw_Customer_360 AS
SELECT
    c.Customer_SK,
    c.Customer_ID,
    c.Gender,
    c.City,
    c.Region,
    c.Loyalty_Tier,
    c.Age_Band,
    c.CLV,
    c.Registration_Date,
    c.Last_Purchase_Date,
    c.Is_Active,
    COUNT(DISTINCT f.Order_ID)                          AS Total_Orders,
    SUM(f.Net_Amount)                                   AS Total_Revenue,
    AVG(f.Net_Amount)                                   AS Avg_Order_Value,
    SUM(CASE WHEN f.Return_Flag = 1 THEN 1 ELSE 0 END)  AS Total_Returns
FROM dbo.Dim_Customer c
LEFT JOIN dbo.Fact_Sales f ON c.Customer_SK = f.Customer_SK
WHERE c.Is_Current = 1
GROUP BY
    c.Customer_SK, c.Customer_ID, c.Gender, c.City,
    c.Region, c.Loyalty_Tier, c.Age_Band, c.CLV,
    c.Registration_Date, c.Last_Purchase_Date, c.Is_Active;
GO

-- Product Performance View
CREATE OR ALTER VIEW dbo.vw_Product_Performance AS
SELECT
    p.Product_SK,
    p.Product_ID,
    p.Category,
    p.Subcategory,
    p.Brand,
    p.Unit_Price,
    p.Cost_Price,
    p.Gross_Margin_Pct,
    p.Stock_Status,
    SUM(f.Quantity)                                     AS Units_Sold,
    SUM(f.Net_Amount)                                   AS Total_Revenue,
    SUM(f.Discount_Amount)                              AS Total_Discount,
    COUNT(DISTINCT f.Order_ID)                          AS Total_Orders,
    SUM(CASE WHEN f.Return_Flag = 1 THEN 1 ELSE 0 END)  AS Total_Returns,
    AVG(d.Actual_Delivery_Days)                         AS Avg_Delivery_Days
FROM dbo.Dim_Product   p
LEFT JOIN dbo.Fact_Sales     f  ON p.Product_SK   = f.Product_SK
LEFT JOIN dbo.Dim_Delivery   d  ON f.Delivery_SK  = d.Delivery_SK
GROUP BY
    p.Product_SK, p.Product_ID, p.Category, p.Subcategory,
    p.Brand, p.Unit_Price, p.Cost_Price, p.Gross_Margin_Pct, p.Stock_Status;
GO


-- ============================================================
-- STEP 16: VERIFICATION QUERIES
--          (Friend had these — kept and improved)
-- ============================================================

-- Row counts for all tables
SELECT COUNT(*) AS Dim_Customer_Count  FROM dbo.Dim_Customer  WHERE Is_Current = 1;
SELECT COUNT(*) AS Dim_Product_Count   FROM dbo.Dim_Product;
SELECT COUNT(*) AS Dim_Date_Count      FROM dbo.Dim_Date;
SELECT COUNT(*) AS Dim_Delivery_Count  FROM dbo.Dim_Delivery;
SELECT COUNT(*) AS Fact_Sales_Count    FROM dbo.Fact_Sales;
SELECT COUNT(*) AS Fact_Inventory_Count FROM dbo.Fact_Inventory;
SELECT COUNT(*) AS Fact_Marketing_Count FROM dbo.Fact_Marketing;

-- Verify SCD Type 2 columns (friend's verification — kept)
SELECT TOP 10
    Customer_SK,
    Customer_ID,
    Loyalty_Tier,
    Region,
    Start_Date,
    End_Date,
    Is_Current
FROM dbo.Dim_Customer
ORDER BY Customer_SK;

-- Verify Time Intelligence flags (new — missing from friend's code)
SELECT TOP 10
    Full_Date,
    [Year],
    Quarter_Name,
    Month_Name,
    Month_Year,
    DayOfWeek,
    Is_Weekend,
    Is_Month_End,
    Fiscal_Year,
    Fiscal_Quarter
FROM dbo.Dim_Date
ORDER BY Date_Key;

-- Validate Star Schema joins (friend's query — kept and improved)
SELECT TOP 10
    f.Order_ID,
    c.Customer_ID,
    c.Loyalty_Tier,
    c.Region,
    p.Category,
    p.Brand,
    d_date.Full_Date        AS Order_Date,
    d_date.Month_Year,
    del.Partner_Name,
    del.Delivery_Status,
    del.Delay_Days,
    f.Net_Amount,
    f.Return_Flag
FROM dbo.Fact_Sales f
JOIN dbo.Dim_Customer  c        ON f.Customer_SK  = c.Customer_SK
JOIN dbo.Dim_Product   p        ON f.Product_SK   = p.Product_SK
JOIN dbo.Dim_Date      d_date   ON f.Date_Key     = d_date.Date_Key
LEFT JOIN dbo.Dim_Delivery del  ON f.Delivery_SK  = del.Delivery_SK
ORDER BY f.Sales_SK;

-- ============================================================
-- END OF PHASE 1
-- ============================================================
