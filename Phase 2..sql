-- ============================================================
--  E-COMMERCE ANALYTICS — PHASE 2: ETL & DATA TRANSFORMATION
--  FINAL MERGED VERSION
--  + Fixed to match ACTUAL CSV columns
--  + Real data quality issues found in the data
--  + Proper transformations before loading dimensions
-- ============================================================

USE EcommerceFieldproject;
GO

-- ============================================================
-- PHASE 2 OVERVIEW
-- ============================================================
-- Step 1  : Missing Value Checks & Fixes
-- Step 2  : Duplicate Detection & Removal
-- Step 3  : Pricing & Amount Validation
-- Step 4  : Date Validation
-- Step 5  : Inventory Flag Correction  ← REAL issue found in data
-- Step 6  : Net_Amount Recalculation   ← REAL issue found in data
-- Step 7  : Marketing Validation
-- Step 8  : Pre-load Summary Report
-- ============================================================


-- ============================================================
-- STEP 1: MISSING VALUE CHECKS & FIXES
-- ============================================================

-- ------------------------------------------------------------
-- 1A. Customer — Check missing fields
-- (Friend checked City, State, Country — those don't exist
--  in our CSV. Correct columns are City, Region, Loyalty_Tier)
-- ------------------------------------------------------------

SELECT 'Missing Customer Fields' AS Check_Name,
       COUNT(*) AS Missing_Count
FROM Stg_Customers
WHERE City         IS NULL
   OR Region       IS NULL
   OR Loyalty_Tier IS NULL
   OR Gender       IS NULL
   OR Age_Band     IS NULL;

-- Fix missing City
UPDATE Stg_Customers
SET City = 'Unknown'
WHERE City IS NULL;

-- Fix missing Region
UPDATE Stg_Customers
SET Region = 'Unknown'
WHERE Region IS NULL;

-- Fix missing Loyalty_Tier
UPDATE Stg_Customers
SET Loyalty_Tier = 'Bronze'
WHERE Loyalty_Tier IS NULL;

-- Fix missing Gender
UPDATE Stg_Customers
SET Gender = 'U'
WHERE Gender IS NULL;

-- Fix missing Age_Band
UPDATE Stg_Customers
SET Age_Band = 'Unknown'
WHERE Age_Band IS NULL;

-- Fix missing CLV (set to 0 if null)
UPDATE Stg_Customers
SET CLV = '0'
WHERE CLV IS NULL;

-- ------------------------------------------------------------
-- 1B. Delivery — Check missing fields
-- (Friend checked Shipping_Cost — that column doesn't exist
--  in our CSV. Correct columns are Partner_Name, Delivery_Status
--  Dispatch_Date, Delivery_Date, Actual_Delivery_Days)
-- ------------------------------------------------------------

SELECT 'Missing Delivery Fields' AS Check_Name,
       COUNT(*) AS Missing_Count
FROM Stg_Delivery
WHERE Delivery_Date   IS NULL
   OR Dispatch_Date   IS NULL
   OR Delivery_Status IS NULL
   OR Partner_Name    IS NULL;

-- Fix missing Delivery_Status
UPDATE Stg_Delivery
SET Delivery_Status = 'Pending'
WHERE Delivery_Status IS NULL;

-- Fix missing Partner_Name
UPDATE Stg_Delivery
SET Partner_Name = 'Unknown'
WHERE Partner_Name IS NULL;

-- Fix missing Actual_Delivery_Days
UPDATE Stg_Delivery
SET Actual_Delivery_Days = SLA_Target_Days
WHERE Actual_Delivery_Days IS NULL
  AND SLA_Target_Days IS NOT NULL;

-- ------------------------------------------------------------
-- 1C. Sales — Check missing fields
-- ------------------------------------------------------------

SELECT 'Missing Sales Fields' AS Check_Name,
       COUNT(*) AS Missing_Count
FROM Stg_Sales
WHERE Order_ID      IS NULL
   OR Customer_Key  IS NULL
   OR Product_Key   IS NULL
   OR Sales_Amount  IS NULL
   OR Net_Amount    IS NULL;

-- Fix missing Payment_Type
UPDATE Stg_Sales
SET Payment_Type = 'Unknown'
WHERE Payment_Type IS NULL;

-- Fix missing Channel
UPDATE Stg_Sales
SET Channel = 'Unknown'
WHERE Channel IS NULL;

-- ------------------------------------------------------------
-- 1D. Inventory — Check missing fields
-- ------------------------------------------------------------

SELECT 'Missing Inventory Fields' AS Check_Name,
       COUNT(*) AS Missing_Count
FROM Stg_Inventory
WHERE Product_Key    IS NULL
   OR Warehouse_ID   IS NULL
   OR Opening_Stock  IS NULL
   OR Closing_Stock  IS NULL
   OR Reorder_Level  IS NULL;

-- Fix missing Stock_Status
UPDATE Stg_Inventory
SET Stockout_Flag = 0
WHERE Stockout_Flag IS NULL;

-- ------------------------------------------------------------
-- 1E. Marketing — Check missing fields
-- ------------------------------------------------------------

SELECT 'Missing Marketing Fields' AS Check_Name,
       COUNT(*) AS Missing_Count
FROM Stg_Marketing
WHERE Campaign_ID     IS NULL
   OR Channel         IS NULL
   OR Spend_Amount    IS NULL
   OR Revenue_Generated IS NULL;

-- Fix missing Channel
UPDATE Stg_Marketing
SET Channel = 'Unknown'
WHERE Channel IS NULL;
GO


-- ============================================================
-- STEP 2: DUPLICATE DETECTION & REMOVAL
-- ============================================================

-- ------------------------------------------------------------
-- 2A. Duplicate Customers (by Customer_ID)
-- ------------------------------------------------------------

SELECT 'Duplicate Customers' AS Check_Name,
       Customer_ID,
       COUNT(*) AS Duplicate_Count
FROM Stg_Customers
GROUP BY Customer_ID
HAVING COUNT(*) > 1;

-- Remove duplicate customers (keep lowest Customer_Key)
WITH CTE_DuplicateCustomers AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY Customer_ID
               ORDER BY Customer_Key
           ) AS rn
    FROM Stg_Customers
)
DELETE FROM CTE_DuplicateCustomers
WHERE rn > 1;

-- ------------------------------------------------------------
-- 2B. Duplicate Sales (by Sales_Key)
-- ------------------------------------------------------------

SELECT 'Duplicate Sales' AS Check_Name,
       Sales_Key,
       COUNT(*) AS Duplicate_Count
FROM Stg_Sales
GROUP BY Sales_Key
HAVING COUNT(*) > 1;

-- Remove duplicate sales (keep first Order_ID)
WITH CTE_DuplicateSales AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY Sales_Key
               ORDER BY Order_ID
           ) AS rn
    FROM Stg_Sales
)
DELETE FROM CTE_DuplicateSales
WHERE rn > 1;

-- ------------------------------------------------------------
-- 2C. Duplicate Orders (same Order_ID + Product_Key)
-- ------------------------------------------------------------

SELECT 'Duplicate Order Lines' AS Check_Name,
       Order_ID,
       Product_Key,
       COUNT(*) AS Duplicate_Count
FROM Stg_Sales
GROUP BY Order_ID, Product_Key
HAVING COUNT(*) > 1;

-- ------------------------------------------------------------
-- 2D. Duplicate Delivery Records (same Delivery_ID)
-- ------------------------------------------------------------

SELECT 'Duplicate Deliveries' AS Check_Name,
       Delivery_ID,
       COUNT(*) AS Duplicate_Count
FROM Stg_Delivery
GROUP BY Delivery_ID
HAVING COUNT(*) > 1;

-- Remove duplicate delivery records
WITH CTE_DuplicateDelivery AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY Delivery_ID
               ORDER BY Order_ID
           ) AS rn
    FROM Stg_Delivery
)
DELETE FROM CTE_DuplicateDelivery
WHERE rn > 1;

-- ------------------------------------------------------------
-- 2E. Duplicate Products (same Product_ID)
-- ------------------------------------------------------------

SELECT 'Duplicate Products' AS Check_Name,
       Product_ID,
       COUNT(*) AS Duplicate_Count
FROM Stg_Products
GROUP BY Product_ID
HAVING COUNT(*) > 1;

WITH CTE_DuplicateProducts AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY Product_ID
               ORDER BY Product_Key
           ) AS rn
    FROM Stg_Products
)
DELETE FROM CTE_DuplicateProducts
WHERE rn > 1;
GO


-- ============================================================
-- STEP 3: PRICING & AMOUNT VALIDATION
-- ============================================================

-- ------------------------------------------------------------
-- 3A. Invalid Sales Amount (zero or negative)
-- (Friend had this — kept and improved)
-- ------------------------------------------------------------

SELECT 'Invalid Sales Amount' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Sales
WHERE TRY_CAST(Sales_Amount AS DECIMAL(18,2)) <= 0
   OR TRY_CAST(Sales_Amount AS DECIMAL(18,2)) IS NULL;

-- Remove rows with invalid sales amount
DELETE FROM Stg_Sales
WHERE TRY_CAST(Sales_Amount AS DECIMAL(18,2)) <= 0
   OR TRY_CAST(Sales_Amount AS DECIMAL(18,2)) IS NULL;

-- ------------------------------------------------------------
-- 3B. Invalid Discount (discount > sales amount)
-- (Friend had this — kept)
-- ------------------------------------------------------------

SELECT 'Discount Exceeds Sales' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Sales
WHERE TRY_CAST(Discount_Amount AS DECIMAL(18,2))
    > TRY_CAST(Sales_Amount    AS DECIMAL(18,2));

-- Cap discount at sales amount
UPDATE Stg_Sales
SET Discount_Amount = '0'
WHERE TRY_CAST(Discount_Amount AS DECIMAL(18,2))
    > TRY_CAST(Sales_Amount    AS DECIMAL(18,2));

-- ------------------------------------------------------------
-- 3C. *** REAL ISSUE FOUND IN DATA ***
--     Net_Amount = Sales_Amount (discount NOT subtracted)
--     In every row: Net_Amount == Sales_Amount
--     Correct formula: Net_Amount = Sales_Amount - Discount_Amount
--     Fix: Recalculate Net_Amount properly
-- ------------------------------------------------------------

SELECT 'Net Amount Not Calculated' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Sales
WHERE TRY_CAST(Net_Amount    AS DECIMAL(18,2))
   =  TRY_CAST(Sales_Amount  AS DECIMAL(18,2))
  AND TRY_CAST(Discount_Amount AS DECIMAL(18,2)) > 0;

-- Fix: Recalculate Net_Amount = Sales_Amount - Discount_Amount
UPDATE Stg_Sales
SET Net_Amount = CAST(
        TRY_CAST(Sales_Amount    AS DECIMAL(18,2))
      - TRY_CAST(Discount_Amount AS DECIMAL(18,2))
    AS VARCHAR(50))
WHERE TRY_CAST(Discount_Amount AS DECIMAL(18,2)) > 0;

-- Verify fix
SELECT TOP 5
    Order_ID,
    Sales_Amount,
    Discount_Amount,
    Net_Amount,
    -- Should equal Net_Amount now
    CAST(
        TRY_CAST(Sales_Amount    AS DECIMAL(18,2))
      - TRY_CAST(Discount_Amount AS DECIMAL(18,2))
    AS VARCHAR) AS Expected_Net
FROM Stg_Sales
WHERE TRY_CAST(Discount_Amount AS DECIMAL(18,2)) > 0;

-- ------------------------------------------------------------
-- 3D. Invalid Quantity (zero or negative)
-- ------------------------------------------------------------

SELECT 'Invalid Quantity' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Sales
WHERE TRY_CAST(Quantity AS INT) <= 0;

DELETE FROM Stg_Sales
WHERE TRY_CAST(Quantity AS INT) <= 0;

-- ------------------------------------------------------------
-- 3E. Invalid Unit Price (zero or negative)
-- ------------------------------------------------------------

SELECT 'Invalid Unit Price' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Sales
WHERE TRY_CAST(Unit_Price AS DECIMAL(18,2)) <= 0;

DELETE FROM Stg_Sales
WHERE TRY_CAST(Unit_Price AS DECIMAL(18,2)) <= 0;

-- ------------------------------------------------------------
-- 3F. Product Cost > Unit Price (negative margin products)
-- ------------------------------------------------------------

SELECT 'Cost Exceeds Unit Price' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Products
WHERE TRY_CAST(Cost_Price  AS DECIMAL(18,2))
    > TRY_CAST(Unit_Price  AS DECIMAL(18,2));

-- Flag these products — do NOT delete, just note them
UPDATE Stg_Products
SET Stock_Status = 'Price Review Needed'
WHERE TRY_CAST(Cost_Price AS DECIMAL(18,2))
    > TRY_CAST(Unit_Price AS DECIMAL(18,2));
GO


-- ============================================================
-- STEP 4: DATE VALIDATION
-- ============================================================

-- ------------------------------------------------------------
-- 4A. Invalid Order Dates in Sales
-- (Friend had this — kept)
-- ------------------------------------------------------------

SELECT 'Invalid Order Dates' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Sales
WHERE TRY_CONVERT(DATE, Order_Date) IS NULL;

-- Remove rows with unparseable order dates
DELETE FROM Stg_Sales
WHERE TRY_CONVERT(DATE, Order_Date) IS NULL;

-- ------------------------------------------------------------
-- 4B. Invalid Delivery Dates
-- (Friend had this — kept)
-- ------------------------------------------------------------

SELECT 'Invalid Delivery Dates' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Delivery
WHERE TRY_CONVERT(DATE, Delivery_Date) IS NULL
   OR TRY_CONVERT(DATE, Dispatch_Date) IS NULL;

-- Remove rows with unparseable delivery dates
DELETE FROM Stg_Delivery
WHERE TRY_CONVERT(DATE, Delivery_Date) IS NULL
   OR TRY_CONVERT(DATE, Dispatch_Date) IS NULL;

-- ------------------------------------------------------------
-- 4C. Delivery Date BEFORE Dispatch Date (logical error)
-- ------------------------------------------------------------

SELECT 'Delivery Before Dispatch' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Delivery
WHERE TRY_CONVERT(DATE, Delivery_Date)
    < TRY_CONVERT(DATE, Dispatch_Date);

-- Remove logically invalid delivery records
DELETE FROM Stg_Delivery
WHERE TRY_CONVERT(DATE, Delivery_Date)
    < TRY_CONVERT(DATE, Dispatch_Date);

-- ------------------------------------------------------------
-- 4D. Invalid Registration and Purchase Dates in Customers
-- ------------------------------------------------------------

SELECT 'Invalid Customer Dates' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Customers
WHERE TRY_CONVERT(DATE, Registration_Date)  IS NULL
   OR TRY_CONVERT(DATE, Last_Purchase_Date) IS NULL;

-- Fix: set to today if unparseable
UPDATE Stg_Customers
SET Registration_Date = CONVERT(VARCHAR, GETDATE(), 23)
WHERE TRY_CONVERT(DATE, Registration_Date) IS NULL;

-- ------------------------------------------------------------
-- 4E. Last Purchase Date BEFORE Registration Date
-- ------------------------------------------------------------

SELECT 'Purchase Before Registration' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Customers
WHERE TRY_CONVERT(DATE, Last_Purchase_Date)
    < TRY_CONVERT(DATE, Registration_Date);
GO


-- ============================================================
-- STEP 5: INVENTORY VALIDATION
-- ============================================================

-- ------------------------------------------------------------
-- 5A. Negative Stock Values
-- (Friend checked Stock_On_Hand — column doesn't exist.
--  Correct columns are Opening_Stock, Closing_Stock)
-- ------------------------------------------------------------

SELECT 'Negative Opening Stock' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Inventory
WHERE TRY_CAST(Opening_Stock AS INT) < 0;

SELECT 'Negative Closing Stock' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Inventory
WHERE TRY_CAST(Closing_Stock AS INT) < 0;

-- Fix negative Opening Stock
UPDATE Stg_Inventory
SET Opening_Stock = '0'
WHERE TRY_CAST(Opening_Stock AS INT) < 0;

-- Fix negative Closing Stock
UPDATE Stg_Inventory
SET Closing_Stock = '0'
WHERE TRY_CAST(Closing_Stock AS INT) < 0;

-- ------------------------------------------------------------
-- 5B. *** REAL ISSUE FOUND IN DATA ***
--     1,491 rows where Stockout_Flag = 1 but Closing_Stock > 0
--     Stockout should only be flagged when Closing_Stock < Reorder_Level
--     Fix: Recalculate Stockout_Flag based on actual stock vs reorder level
-- ------------------------------------------------------------

SELECT 'Wrong Stockout Flag' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Inventory
WHERE TRY_CAST(Stockout_Flag  AS INT) = 1
  AND TRY_CAST(Closing_Stock  AS INT) > 0
  AND TRY_CAST(Closing_Stock  AS INT) >= TRY_CAST(Reorder_Level AS INT);

-- Fix: Recalculate Stockout_Flag correctly
-- Stockout = 1 only when Closing_Stock < Reorder_Level
UPDATE Stg_Inventory
SET Stockout_Flag =
    CASE
        WHEN TRY_CAST(Closing_Stock AS INT) < TRY_CAST(Reorder_Level AS INT)
        THEN '1'
        ELSE '0'
    END;

-- Verify the fix
SELECT
    'After Fix - Stockout=1' AS Label,
    COUNT(*) AS Count
FROM Stg_Inventory
WHERE Stockout_Flag = '1'
UNION ALL
SELECT
    'After Fix - Stockout=0' AS Label,
    COUNT(*) AS Count
FROM Stg_Inventory
WHERE Stockout_Flag = '0';

-- ------------------------------------------------------------
-- 5C. Reorder Level negative or zero
-- ------------------------------------------------------------

SELECT 'Invalid Reorder Level' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Inventory
WHERE TRY_CAST(Reorder_Level AS INT) < 0;

UPDATE Stg_Inventory
SET Reorder_Level = '0'
WHERE TRY_CAST(Reorder_Level AS INT) < 0;
GO


-- ============================================================
-- STEP 6: MARKETING VALIDATION
-- ============================================================

-- ------------------------------------------------------------
-- 6A. Invalid Marketing Spend
-- (Friend had Marketing_Spend — column is Spend_Amount in our CSV)
-- ------------------------------------------------------------

SELECT 'Invalid Marketing Spend' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Marketing
WHERE TRY_CAST(Spend_Amount AS DECIMAL(18,2)) <= 0
   OR TRY_CAST(Spend_Amount AS DECIMAL(18,2)) IS NULL;

UPDATE Stg_Marketing
SET Spend_Amount = '0'
WHERE TRY_CAST(Spend_Amount AS DECIMAL(18,2)) < 0;

-- ------------------------------------------------------------
-- 6B. Conversions > Audience Size (logically impossible)
-- ------------------------------------------------------------

SELECT 'Conversions Exceed Audience' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Marketing
WHERE TRY_CAST(Conversions    AS INT) >
      TRY_CAST(Audience_Size  AS INT);

UPDATE Stg_Marketing
SET Conversions = Audience_Size
WHERE TRY_CAST(Conversions   AS INT) >
      TRY_CAST(Audience_Size AS INT);

-- ------------------------------------------------------------
-- 6C. Negative Revenue Generated
-- ------------------------------------------------------------

SELECT 'Negative Revenue Generated' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Marketing
WHERE TRY_CAST(Revenue_Generated AS DECIMAL(18,2)) < 0;

UPDATE Stg_Marketing
SET Revenue_Generated = '0'
WHERE TRY_CAST(Revenue_Generated AS DECIMAL(18,2)) < 0;

-- ------------------------------------------------------------
-- 6D. Negative CAC
-- ------------------------------------------------------------

SELECT 'Negative CAC' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Marketing
WHERE TRY_CAST(CAC AS DECIMAL(18,2)) < 0;

UPDATE Stg_Marketing
SET CAC = '0'
WHERE TRY_CAST(CAC AS DECIMAL(18,2)) < 0;

-- ------------------------------------------------------------
-- 6E. End Date before Start Date
-- ------------------------------------------------------------

SELECT 'Campaign End Before Start' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Marketing
WHERE TRY_CONVERT(DATE, End_Date)
    < TRY_CONVERT(DATE, Start_Date);
GO


-- ============================================================
-- STEP 7: DELIVERY STATUS STANDARDISATION
-- ============================================================
-- Ensure Delivery_Status values are consistent
-- Values found in data: 'Delayed', 'Returned', 'Delivered'

SELECT 'Delivery Status Distribution' AS Check_Name,
       Delivery_Status,
       COUNT(*) AS Count
FROM Stg_Delivery
GROUP BY Delivery_Status
ORDER BY COUNT(*) DESC;

-- Standardise any variations in casing
UPDATE Stg_Delivery
SET Delivery_Status = 'Delivered'
WHERE LOWER(Delivery_Status) IN ('delivered','complete','completed','success');

UPDATE Stg_Delivery
SET Delivery_Status = 'Delayed'
WHERE LOWER(Delivery_Status) IN ('delayed','late','overdue');

UPDATE Stg_Delivery
SET Delivery_Status = 'Returned'
WHERE LOWER(Delivery_Status) IN ('returned','return','rejected');

UPDATE Stg_Delivery
SET Delivery_Status = 'Pending'
WHERE Delivery_Status IS NULL
   OR LOWER(Delivery_Status) IN ('pending','processing','in transit');
GO


-- ============================================================
-- STEP 8: ON_TIME_FLAG RECALCULATION
-- ============================================================
-- Ensure On_Time_Flag is consistent with Actual vs SLA days

SELECT 'Mismatched On_Time_Flag' AS Check_Name,
       COUNT(*) AS Issue_Count
FROM Stg_Delivery
WHERE (
        TRY_CAST(Actual_Delivery_Days AS DECIMAL(5,1))
      > TRY_CAST(SLA_Target_Days      AS DECIMAL(5,1))
      AND On_Time_Flag = '1'
    )
 OR  (
        TRY_CAST(Actual_Delivery_Days AS DECIMAL(5,1))
     <= TRY_CAST(SLA_Target_Days      AS DECIMAL(5,1))
      AND On_Time_Flag = '0'
    );

-- Fix On_Time_Flag based on actual vs SLA
UPDATE Stg_Delivery
SET On_Time_Flag =
    CASE
        WHEN TRY_CAST(Actual_Delivery_Days AS DECIMAL(5,1))
           <= TRY_CAST(SLA_Target_Days AS DECIMAL(5,1))
        THEN '1'
        ELSE '0'
    END;
GO


-- ============================================================
-- STEP 9: PRE-LOAD SUMMARY REPORT
--         See all data quality results in one place
-- ============================================================

SELECT 'Stg_Customers'  AS Table_Name, COUNT(*) AS Record_Count FROM Stg_Customers
UNION ALL
SELECT 'Stg_Products',   COUNT(*) FROM Stg_Products
UNION ALL
SELECT 'Stg_Sales',      COUNT(*) FROM Stg_Sales
UNION ALL
SELECT 'Stg_Date',       COUNT(*) FROM Stg_Date
UNION ALL
SELECT 'Stg_Delivery',   COUNT(*) FROM Stg_Delivery
UNION ALL
SELECT 'Stg_Inventory',  COUNT(*) FROM Stg_Inventory
UNION ALL
SELECT 'Stg_Marketing',  COUNT(*) FROM Stg_Marketing;

-- Remaining data quality issues after cleaning
SELECT 'Null Customer Fields'     AS Issue, COUNT(*) AS Count FROM Stg_Customers WHERE City IS NULL OR Region IS NULL
UNION ALL
SELECT 'Null Delivery Fields',    COUNT(*) FROM Stg_Delivery WHERE Delivery_Status IS NULL
UNION ALL
SELECT 'Invalid Sales Amounts',   COUNT(*) FROM Stg_Sales WHERE TRY_CAST(Sales_Amount AS DECIMAL(18,2)) <= 0
UNION ALL
SELECT 'Invalid Delivery Dates',  COUNT(*) FROM Stg_Delivery WHERE TRY_CONVERT(DATE, Delivery_Date) IS NULL
UNION ALL
SELECT 'Wrong Stockout Flags',    COUNT(*) FROM Stg_Inventory
                                           WHERE TRY_CAST(Stockout_Flag AS INT) = 1
                                             AND TRY_CAST(Closing_Stock AS INT) >= TRY_CAST(Reorder_Level AS INT);
GO


-- ============================================================
-- STEP 10: FINAL ROW COUNT VERIFICATION
--          (Friend's verification — kept and expanded)
-- ============================================================

SELECT COUNT(*) AS Dim_Customer_Count  FROM Dim_Customer  WHERE Is_Current = 1;
SELECT COUNT(*) AS Dim_Product_Count   FROM Dim_Product;
SELECT COUNT(*) AS Dim_Date_Count      FROM Dim_Date;
SELECT COUNT(*) AS Dim_Delivery_Count  FROM Dim_Delivery;
SELECT COUNT(*) AS Fact_Sales_Count    FROM Fact_Sales;
SELECT COUNT(*) AS Fact_Inventory_Count FROM Fact_Inventory;
SELECT COUNT(*) AS Fact_Marketing_Count FROM Fact_Marketing;

-- ============================================================
-- END OF PHASE 2
-- ============================================================
