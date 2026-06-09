-- ============================================================
--  E-COMMERCE ANALYTICS — PHASE 3: SQL ANALYTICS
--  All 5 business questions answered using:
--  CTEs, Window Functions, Subqueries, Ranking Logic
-- ============================================================

USE EcommerceFieldproject;
GO

-- ============================================================
-- QUESTION 1:
-- Identify the top 10 customers contributing the highest
-- revenue and calculate their Customer Lifetime Value (CLV).
-- Also rank these customers within each region.
-- ============================================================

-- -------------------------------------------------------
-- APPROACH:
-- CTE 1 → Aggregate total revenue per customer from Fact_Sales
-- CTE 2 → Join with Dim_Customer to get CLV and Region
-- CTE 3 → Rank globally (top 10) AND within each region
-- Final  → Filter top 10 globally, show regional rank too
-- -------------------------------------------------------

WITH Customer_Revenue AS (
    -- Step 1: Total revenue, orders, returns per customer
    SELECT
        f.Customer_SK,
        COUNT(DISTINCT f.Order_ID)                          AS Total_Orders,
        SUM(f.Quantity)                                     AS Total_Units_Bought,
        SUM(f.Sales_Amount)                                 AS Gross_Revenue,
        SUM(f.Discount_Amount)                              AS Total_Discount,
        SUM(f.Net_Amount)                                   AS Net_Revenue,
        SUM(CASE WHEN f.Return_Flag = 1 THEN 1 ELSE 0 END)  AS Total_Returns,
        AVG(f.Net_Amount)                                   AS Avg_Order_Value
    FROM dbo.Fact_Sales f
    GROUP BY f.Customer_SK
),

Customer_Profile AS (
    -- Step 2: Combine revenue with customer dimension attributes
    SELECT
        cr.Customer_SK,
        c.Customer_ID,
        c.Region,
        c.City,
        c.Loyalty_Tier,
        c.Gender,
        c.Age_Band,
        c.CLV,                                -- CLV from dimension
        cr.Total_Orders,
        cr.Total_Units_Bought,
        cr.Gross_Revenue,
        cr.Total_Discount,
        cr.Net_Revenue,
        cr.Total_Returns,
        cr.Avg_Order_Value,

        -- Return Rate %
        ROUND(
            CAST(cr.Total_Returns AS FLOAT)
            / NULLIF(cr.Total_Orders, 0) * 100, 2
        )                                     AS Return_Rate_Pct,

        -- Discount % given to this customer
        ROUND(
            cr.Total_Discount
            / NULLIF(cr.Gross_Revenue, 0) * 100, 2
        )                                     AS Discount_Rate_Pct
    FROM Customer_Revenue cr
    JOIN dbo.Dim_Customer c
        ON cr.Customer_SK = c.Customer_SK
    WHERE c.Is_Current = 1
),

Customer_Ranked AS (
    -- Step 3: Rank globally and within each region
    SELECT
        cp.*,

        -- Global revenue rank (1 = highest revenue overall)
        RANK() OVER (
            ORDER BY cp.Net_Revenue DESC
        )                                     AS Global_Revenue_Rank,

        -- Regional revenue rank (1 = highest in that region)
        RANK() OVER (
            PARTITION BY cp.Region
            ORDER BY cp.Net_Revenue DESC
        )                                     AS Regional_Revenue_Rank,

        -- CLV rank (who has highest lifetime value)
        RANK() OVER (
            ORDER BY cp.CLV DESC
        )                                     AS CLV_Rank
    FROM Customer_Profile cp
)

-- Final Output: Top 10 customers by global revenue
SELECT
    Global_Revenue_Rank     AS [Overall Rank],
    Customer_ID,
    Region,
    City,
    Loyalty_Tier,
    Gender,
    Age_Band,
    Total_Orders,
    Total_Units_Bought,
    ROUND(Gross_Revenue, 2)  AS Gross_Revenue,
    ROUND(Total_Discount,2)  AS Total_Discount,
    ROUND(Net_Revenue, 2)    AS Net_Revenue,
    ROUND(Avg_Order_Value,2) AS Avg_Order_Value,
    Total_Returns,
    Return_Rate_Pct,
    Discount_Rate_Pct,
    CLV,
    CLV_Rank,
    Regional_Revenue_Rank    AS [Rank Within Region]
FROM Customer_Ranked
WHERE Global_Revenue_Rank <= 10
ORDER BY Global_Revenue_Rank;
GO


-- ============================================================
-- QUESTION 2:
-- Analyze product risk by identifying products with high
-- delivery delays, high discounts, and high order volumes.
-- Rank products based on a calculated risk score.
-- ============================================================

-- -------------------------------------------------------
-- APPROACH:
-- CTE 1 → Get delivery delay stats per product
-- CTE 2 → Get sales stats (discount, volume) per product
-- CTE 3 → Combine and calculate Risk Score (0-100)
--          Risk Score = weighted combination of:
--            40% Delivery Delay Score
--            35% Discount Rate Score
--            25% Return Rate Score
-- CTE 4 → Rank by risk score
-- -------------------------------------------------------

WITH Product_Delivery_Stats AS (
    -- Step 1: Delivery delay stats per product
    SELECT
        f.Product_SK,
        COUNT(DISTINCT f.Order_ID)                              AS Total_Deliveries,
        AVG(del.Actual_Delivery_Days)                           AS Avg_Delivery_Days,
        AVG(del.SLA_Target_Days)                                AS Avg_SLA_Days,
        AVG(del.Actual_Delivery_Days - del.SLA_Target_Days)     AS Avg_Delay_Days,
        SUM(CASE WHEN del.On_Time_Flag = 0 THEN 1 ELSE 0 END)   AS Delayed_Orders,
        ROUND(
            CAST(SUM(CASE WHEN del.On_Time_Flag = 0 THEN 1 ELSE 0 END) AS FLOAT)
            / NULLIF(COUNT(DISTINCT f.Order_ID), 0) * 100, 2
        )                                                        AS Delay_Rate_Pct
    FROM dbo.Fact_Sales f
    JOIN dbo.Dim_Delivery del ON f.Delivery_SK = del.Delivery_SK
    GROUP BY f.Product_SK
),

Product_Sales_Stats AS (
    -- Step 2: Sales performance stats per product
    SELECT
        f.Product_SK,
        COUNT(DISTINCT f.Order_ID)                              AS Total_Orders,
        SUM(f.Quantity)                                         AS Total_Units_Sold,
        SUM(f.Net_Amount)                                       AS Total_Revenue,
        SUM(f.Discount_Amount)                                  AS Total_Discount,
        SUM(f.Sales_Amount)                                     AS Gross_Revenue,
        ROUND(
            SUM(f.Discount_Amount)
            / NULLIF(SUM(f.Sales_Amount), 0) * 100, 2
        )                                                        AS Discount_Rate_Pct,
        SUM(CASE WHEN f.Return_Flag = 1 THEN 1 ELSE 0 END)      AS Total_Returns,
        ROUND(
            CAST(SUM(CASE WHEN f.Return_Flag = 1 THEN 1 ELSE 0 END) AS FLOAT)
            / NULLIF(COUNT(DISTINCT f.Order_ID), 0) * 100, 2
        )                                                        AS Return_Rate_Pct
    FROM dbo.Fact_Sales f
    GROUP BY f.Product_SK
),

Product_Risk_Scored AS (
    -- Step 3: Join everything and calculate Risk Score
    SELECT
        p.Product_ID,
        p.Category,
        p.Subcategory,
        p.Brand,
        p.Unit_Price,
        p.Gross_Margin_Pct,

        -- Sales metrics
        ss.Total_Orders,
        ss.Total_Units_Sold,
        ROUND(ss.Total_Revenue, 2)      AS Total_Revenue,
        ss.Discount_Rate_Pct,
        ss.Return_Rate_Pct,

        -- Delivery metrics
        ROUND(ds.Avg_Delivery_Days, 2)  AS Avg_Delivery_Days,
        ROUND(ds.Avg_Delay_Days, 2)     AS Avg_Delay_Days,
        ds.Delay_Rate_Pct,

        -- *** RISK SCORE FORMULA ***
        -- Each component normalised to 0-100 scale then weighted
        -- Delay Score    : 40% weight (delay > 5 days = high risk)
        -- Discount Score : 35% weight (discount > 50% = high risk)
        -- Return Score   : 25% weight (return  > 30% = high risk)
        ROUND(
            (LEAST(ds.Avg_Delay_Days   / 5.0,  1.0) * 40)   -- Delay component
          + (LEAST(ss.Discount_Rate_Pct / 50.0, 1.0) * 35)  -- Discount component
          + (LEAST(ss.Return_Rate_Pct  / 30.0,  1.0) * 25)  -- Return component
        , 2)                                                   AS Risk_Score,

        -- Risk Category
        CASE
            WHEN (LEAST(ds.Avg_Delay_Days / 5.0, 1.0) * 40)
               + (LEAST(ss.Discount_Rate_Pct / 50.0, 1.0) * 35)
               + (LEAST(ss.Return_Rate_Pct / 30.0, 1.0) * 25) >= 70
                THEN 'HIGH RISK'
            WHEN (LEAST(ds.Avg_Delay_Days / 5.0, 1.0) * 40)
               + (LEAST(ss.Discount_Rate_Pct / 50.0, 1.0) * 35)
               + (LEAST(ss.Return_Rate_Pct / 30.0, 1.0) * 25) >= 40
                THEN 'MEDIUM RISK'
            ELSE 'LOW RISK'
        END                                                    AS Risk_Category

    FROM dbo.Dim_Product p
    JOIN Product_Sales_Stats    ss ON p.Product_SK = ss.Product_SK
    JOIN Product_Delivery_Stats ds ON p.Product_SK = ds.Product_SK
),

Product_Risk_Ranked AS (
    -- Step 4: Rank products by risk score
    SELECT
        *,
        -- Overall risk rank
        RANK() OVER (
            ORDER BY Risk_Score DESC
        )                           AS Overall_Risk_Rank,

        -- Risk rank within each category
        RANK() OVER (
            PARTITION BY Category
            ORDER BY Risk_Score DESC
        )                           AS Category_Risk_Rank
    FROM Product_Risk_Scored
)

-- Final Output: Top 20 highest risk products
SELECT
    Overall_Risk_Rank       AS [Risk Rank],
    Product_ID,
    Category,
    Subcategory,
    Brand,
    Risk_Score,
    Risk_Category,
    Delay_Rate_Pct,
    Avg_Delay_Days,
    Discount_Rate_Pct,
    Return_Rate_Pct,
    Total_Orders,
    Total_Units_Sold,
    Total_Revenue,
    Gross_Margin_Pct,
    Category_Risk_Rank      AS [Risk Rank in Category]
FROM Product_Risk_Ranked
WHERE Overall_Risk_Rank <= 20
ORDER BY Overall_Risk_Rank;
GO


-- ============================================================
-- QUESTION 3:
-- Calculate month-over-month revenue growth and identify
-- the months where revenue declined compared to previous month.
-- ============================================================

-- -------------------------------------------------------
-- APPROACH:
-- CTE 1 → Aggregate revenue per month from Fact_Sales + Dim_Date
-- CTE 2 → Use LAG() window function to get previous month revenue
-- CTE 3 → Calculate MoM growth % and flag declining months
-- -------------------------------------------------------

WITH Monthly_Revenue AS (
    -- Step 1: Total revenue by month
    SELECT
        d.[Year],
        d.[Month],
        d.Month_Name,
        d.Month_Year,
        d.Quarter_Name,
        COUNT(DISTINCT f.Order_ID)                          AS Total_Orders,
        SUM(f.Quantity)                                     AS Total_Units,
        SUM(f.Sales_Amount)                                 AS Gross_Revenue,
        SUM(f.Discount_Amount)                              AS Total_Discount,
        SUM(f.Net_Amount)                                   AS Net_Revenue,
        SUM(CASE WHEN f.Return_Flag = 1 THEN 1 ELSE 0 END)  AS Total_Returns,
        COUNT(DISTINCT f.Customer_SK)                       AS Unique_Customers
    FROM dbo.Fact_Sales f
    JOIN dbo.Dim_Date   d ON f.Date_Key = d.Date_Key
    GROUP BY d.[Year], d.[Month], d.Month_Name, d.Month_Year, d.Quarter_Name
),

MoM_Calculation AS (
    -- Step 2: LAG to get previous month revenue, then calculate growth
    SELECT
        [Year],
        [Month],
        Month_Name,
        Month_Year,
        Quarter_Name,
        Total_Orders,
        Total_Units,
        ROUND(Gross_Revenue, 2)     AS Gross_Revenue,
        ROUND(Total_Discount, 2)    AS Total_Discount,
        ROUND(Net_Revenue, 2)       AS Net_Revenue,
        Total_Returns,
        Unique_Customers,

        -- Previous month revenue using LAG window function
        LAG(Net_Revenue, 1) OVER (
            ORDER BY [Year], [Month]
        )                           AS Prev_Month_Revenue,

        -- Month-over-month absolute change
        Net_Revenue - LAG(Net_Revenue, 1) OVER (
            ORDER BY [Year], [Month]
        )                           AS MoM_Revenue_Change,

        -- Month-over-month growth percentage
        ROUND(
            (Net_Revenue - LAG(Net_Revenue, 1) OVER (ORDER BY [Year], [Month]))
            / NULLIF(LAG(Net_Revenue, 1) OVER (ORDER BY [Year], [Month]), 0)
            * 100
        , 2)                        AS MoM_Growth_Pct,

        -- Running total revenue (cumulative for the year)
        SUM(Net_Revenue) OVER (
            PARTITION BY [Year]
            ORDER BY [Month]
            ROWS UNBOUNDED PRECEDING
        )                           AS YTD_Revenue,

        -- Revenue rank within year (which month had highest revenue)
        RANK() OVER (
            PARTITION BY [Year]
            ORDER BY Net_Revenue DESC
        )                           AS Monthly_Revenue_Rank
    FROM Monthly_Revenue
)

-- Final Output: All months with MoM growth analysis
SELECT
    Month_Year,
    Month_Name,
    Quarter_Name,
    Total_Orders,
    Total_Units,
    Unique_Customers,
    Gross_Revenue,
    Total_Discount,
    Net_Revenue,
    ROUND(Prev_Month_Revenue, 2)    AS Prev_Month_Revenue,
    ROUND(MoM_Revenue_Change, 2)    AS MoM_Revenue_Change,
    MoM_Growth_Pct                  AS [MoM Growth %],
    ROUND(YTD_Revenue, 2)           AS YTD_Revenue,
    Monthly_Revenue_Rank            AS [Month Rank in Year],

    -- Flag declining months
    CASE
        WHEN MoM_Growth_Pct < 0  THEN '🔴 DECLINED'
        WHEN MoM_Growth_Pct = 0  THEN '🟡 FLAT'
        WHEN MoM_Growth_Pct < 5  THEN '🟢 SLOW GROWTH'
        WHEN MoM_Growth_Pct < 15 THEN '🟢 GROWTH'
        ELSE                          '🟢 STRONG GROWTH'
    END                             AS Revenue_Trend,

    Total_Returns
FROM MoM_Calculation
ORDER BY [Year], [Month];
GO


-- ============================================================
-- QUESTION 4:
-- Identify products where inventory levels fall below the
-- reorder level and analyze how this impacts sales performance.
-- ============================================================

-- -------------------------------------------------------
-- APPROACH:
-- CTE 1 → Get worst inventory snapshot per product
--         (min closing stock vs reorder level)
-- CTE 2 → Get sales performance per product
-- CTE 3 → Join and calculate stockout impact on sales
-- CTE 4 → Rank products by stockout severity + sales impact
-- -------------------------------------------------------

WITH Inventory_Status AS (
    -- Step 1: Current and worst inventory per product per warehouse
    SELECT
        i.Product_SK,
        i.Warehouse_ID,
        MIN(i.Closing_Stock)                            AS Min_Stock,
        MAX(i.Closing_Stock)                            AS Max_Stock,
        AVG(i.Closing_Stock)                            AS Avg_Stock,
        MAX(i.Reorder_Level)                            AS Reorder_Level,

        -- FIXED HERE
        SUM(CAST(i.Stockout_Flag AS INT))               AS Stockout_Days,

        COUNT(*)                                        AS Total_Days_Tracked,

        -- FIXED HERE
        ROUND(
            CAST(SUM(CAST(i.Stockout_Flag AS INT)) AS FLOAT)
            / NULLIF(COUNT(*), 0) * 100, 2
        )                                               AS Stockout_Frequency_Pct,

        -- How far below reorder level at worst point
        MAX(i.Reorder_Level) - MIN(i.Closing_Stock)    AS Max_Stock_Gap

    FROM dbo.Fact_Inventory i
    GROUP BY i.Product_SK, i.Warehouse_ID
),

Stockout_Products AS (
    -- Step 2: Filter only products that went below reorder level
    SELECT
        ist.*,
        p.Product_ID,
        p.Category,
        p.Subcategory,
        p.Brand,
        p.Unit_Price,
        p.Stock_Status,

        -- Stockout severity classification
        CASE
            WHEN ist.Min_Stock = 0
                THEN 'COMPLETE STOCKOUT'
            WHEN ist.Min_Stock < ist.Reorder_Level * 0.5
                THEN 'CRITICAL'
            WHEN ist.Min_Stock < ist.Reorder_Level
                THEN 'BELOW REORDER'
            ELSE 'ADEQUATE'
        END                                             AS Stockout_Severity

    FROM Inventory_Status ist
    JOIN dbo.Dim_Product p
        ON ist.Product_SK = p.Product_SK

    WHERE ist.Min_Stock < ist.Reorder_Level
),

Product_Sales_Impact AS (
    -- Step 3: Sales performance of those stockout products
    SELECT
        f.Product_SK,
        COUNT(DISTINCT f.Order_ID)                      AS Total_Orders,
        SUM(f.Quantity)                                 AS Units_Sold,
        ROUND(SUM(f.Net_Amount), 2)                     AS Total_Revenue,
        ROUND(AVG(f.Net_Amount), 2)                     AS Avg_Order_Value,

        SUM(
            CASE
                WHEN f.Return_Flag = 1 THEN 1
                ELSE 0
            END
        )                                               AS Returns,

        -- Orders per month (how active this product is)
        ROUND(
            CAST(COUNT(DISTINCT f.Order_ID) AS FLOAT)
            / 12.0, 1
        )                                               AS Avg_Monthly_Orders

    FROM dbo.Fact_Sales f
    GROUP BY f.Product_SK
),

Stockout_Impact_Final AS (
    -- Step 4: Combine inventory status with sales impact
    SELECT
        sp.Product_ID,
        sp.Category,
        sp.Subcategory,
        sp.Brand,
        sp.Warehouse_ID,
        sp.Unit_Price,
        sp.Stock_Status,
        sp.Stockout_Severity,
        sp.Min_Stock,
        sp.Reorder_Level,
        sp.Max_Stock_Gap,
        sp.Stockout_Days,
        sp.Stockout_Frequency_Pct,

        -- Sales metrics
        ISNULL(psi.Total_Orders, 0)         AS Total_Orders,
        ISNULL(psi.Units_Sold, 0)           AS Units_Sold,
        ISNULL(psi.Total_Revenue, 0)        AS Total_Revenue,
        ISNULL(psi.Avg_Order_Value, 0)      AS Avg_Order_Value,
        ISNULL(psi.Returns, 0)              AS Returns,
        ISNULL(psi.Avg_Monthly_Orders, 0)   AS Avg_Monthly_Orders,

        -- Estimated revenue lost due to stockout
        -- (avg monthly orders × stockout days / 30 × avg order value)
        ROUND(
            ISNULL(psi.Avg_Monthly_Orders, 0)
            * (sp.Stockout_Days / 30.0)
            * ISNULL(psi.Avg_Order_Value, 0)
        , 2)                                AS Estimated_Lost_Revenue,

        -- Rank by revenue impact
        RANK() OVER (
            ORDER BY
                ISNULL(psi.Total_Revenue, 0) DESC,
                sp.Stockout_Days DESC
        )                                   AS Impact_Rank,

        -- Rank within category
        RANK() OVER (
            PARTITION BY sp.Category
            ORDER BY sp.Stockout_Days DESC
        )                                   AS Category_Stockout_Rank

    FROM Stockout_Products sp
    LEFT JOIN Product_Sales_Impact psi
        ON sp.Product_SK = psi.Product_SK
)

-- Final Output
SELECT
    Impact_Rank             AS [Impact Rank],
    Product_ID,
    Category,
    Subcategory,
    Brand,
    Warehouse_ID,
    Stockout_Severity,
    Min_Stock               AS [Lowest Stock Recorded],
    Reorder_Level,
    Max_Stock_Gap           AS [Units Below Reorder],
    Stockout_Days           AS [Days Below Reorder],
    Stockout_Frequency_Pct  AS [Stockout Frequency %],
    Total_Orders,
    Units_Sold,
    Total_Revenue,
    Avg_Order_Value,
    Returns,
    Estimated_Lost_Revenue,
    Category_Stockout_Rank  AS [Rank in Category]

FROM Stockout_Impact_Final
ORDER BY Impact_Rank;
GO

-- ============================================================
-- QUESTION 5:
-- Calculate marketing channel performance by computing ROI
-- and conversion rates. Identify best-performing and most
-- efficient channels.
-- ============================================================

-- -------------------------------------------------------
-- APPROACH:
-- CTE 1 → Aggregate all campaign metrics by channel
-- CTE 2 → Calculate ROI, Conversion Rate, CAC, Efficiency
-- CTE 3 → Rank channels on multiple dimensions
--          Best Overall    = highest ROI
--          Most Efficient  = lowest CAC
--          Best Volume     = highest conversions
-- -------------------------------------------------------

WITH Campaign_Details AS (
    -- Step 1: All campaign data with date info
    SELECT
        m.Campaign_ID,
        m.Channel,
        m.Audience_Size,
        m.Conversions,
        m.Spend_Amount,
        m.Revenue_Generated,
        m.CAC,
        d_start.Month_Name      AS Campaign_Month,
        d_start.[Year]          AS Campaign_Year,
        d_start.Quarter_Name    AS Campaign_Quarter,

        -- Campaign duration in days
        DATEDIFF(DAY,
            d_start.Full_Date,
            d_end.Full_Date
        ) + 1                   AS Campaign_Duration_Days,

        -- Daily spend rate
        ROUND(m.Spend_Amount
            / NULLIF(DATEDIFF(DAY, d_start.Full_Date, d_end.Full_Date) + 1, 0)
        , 2)                    AS Daily_Spend,

        -- Campaign-level ROI
        ROUND(
            (m.Revenue_Generated - m.Spend_Amount)
            / NULLIF(m.Spend_Amount, 0) * 100
        , 2)                    AS Campaign_ROI_Pct,

        -- Campaign-level Conversion Rate
        ROUND(
            CAST(m.Conversions AS FLOAT)
            / NULLIF(m.Audience_Size, 0) * 100
        , 4)                    AS Campaign_Conv_Rate_Pct,

        -- Revenue per conversion
        ROUND(
            m.Revenue_Generated
            / NULLIF(m.Conversions, 0)
        , 2)                    AS Revenue_Per_Conversion
    FROM dbo.Fact_Marketing m
    JOIN dbo.Dim_Date d_start ON m.Start_Date_Key = d_start.Date_Key
    JOIN dbo.Dim_Date d_end   ON m.End_Date_Key   = d_end.Date_Key
),

Channel_Summary AS (
    -- Step 2: Roll up to channel level
    SELECT
        Channel,
        COUNT(Campaign_ID)                      AS Total_Campaigns,

        -- Reach & conversions
        SUM(Audience_Size)                      AS Total_Audience,
        SUM(Conversions)                        AS Total_Conversions,

        -- Financials
        ROUND(SUM(Spend_Amount), 2)             AS Total_Spend,
        ROUND(SUM(Revenue_Generated), 2)        AS Total_Revenue,
        ROUND(SUM(Revenue_Generated)
              - SUM(Spend_Amount), 2)           AS Total_Profit,

        -- Channel-level KPIs
        ROUND(
            (SUM(Revenue_Generated) - SUM(Spend_Amount))
            / NULLIF(SUM(Spend_Amount), 0) * 100
        , 2)                                    AS ROI_Pct,

        ROUND(
            CAST(SUM(Conversions) AS FLOAT)
            / NULLIF(SUM(Audience_Size), 0) * 100
        , 4)                                    AS Conversion_Rate_Pct,

        -- Average CAC for this channel
        ROUND(AVG(CAC), 2)                      AS Avg_CAC,

        -- Revenue per conversion (value of each customer acquired)
        ROUND(
            SUM(Revenue_Generated)
            / NULLIF(SUM(Conversions), 0)
        , 2)                                    AS Revenue_Per_Conversion,

        -- Revenue per ₹1 spent (efficiency ratio)
        ROUND(
            SUM(Revenue_Generated)
            / NULLIF(SUM(Spend_Amount), 0)
        , 2)                                    AS Revenue_Per_Rupee_Spent,

        -- Best and worst campaign ROI within this channel
        ROUND(MAX(Campaign_ROI_Pct), 2)         AS Best_Campaign_ROI,
        ROUND(MIN(Campaign_ROI_Pct), 2)         AS Worst_Campaign_ROI,
        ROUND(AVG(Campaign_ROI_Pct), 2)         AS Avg_Campaign_ROI,
        ROUND(AVG(Campaign_Duration_Days), 1)   AS Avg_Campaign_Duration_Days
    FROM Campaign_Details
    GROUP BY Channel
),

Channel_Ranked AS (
    -- Step 3: Multi-dimensional ranking of channels
    SELECT
        cs.*,

        -- Rank by ROI (best return on investment)
        RANK() OVER (
            ORDER BY ROI_Pct DESC
        )                                       AS ROI_Rank,

        -- Rank by conversion rate (best at converting audience)
        RANK() OVER (
            ORDER BY Conversion_Rate_Pct DESC
        )                                       AS Conversion_Rank,

        -- Rank by lowest CAC (most efficient customer acquisition)
        RANK() OVER (
            ORDER BY Avg_CAC ASC
        )                                       AS CAC_Efficiency_Rank,

        -- Rank by total revenue generated
        RANK() OVER (
            ORDER BY Total_Revenue DESC
        )                                       AS Revenue_Rank,

        -- Rank by volume of conversions
        RANK() OVER (
            ORDER BY Total_Conversions DESC
        )                                       AS Volume_Rank,

        -- Overall performance score
        -- (average of all rank positions — lower = better)
        ROUND((
            RANK() OVER (ORDER BY ROI_Pct DESC)
          + RANK() OVER (ORDER BY Conversion_Rate_Pct DESC)
          + RANK() OVER (ORDER BY Avg_CAC ASC)
          + RANK() OVER (ORDER BY Total_Revenue DESC)
        ) / 4.0, 2)                             AS Overall_Score

    FROM Channel_Summary cs
)

-- Final Output: Channel performance with rankings
SELECT
    ROI_Rank                AS [ROI Rank],
    Channel,
    Total_Campaigns,
    Total_Audience,
    Total_Conversions,
    Conversion_Rate_Pct     AS [Conversion Rate %],
    Total_Spend,
    Total_Revenue,
    Total_Profit,
    ROI_Pct                 AS [ROI %],
    Avg_CAC                 AS [Avg CAC (₹)],
    Revenue_Per_Conversion  AS [Revenue Per Conversion],
    Revenue_Per_Rupee_Spent AS [Revenue Per ₹1 Spent],
    Best_Campaign_ROI,
    Worst_Campaign_ROI,
    Avg_Campaign_ROI,
    Avg_Campaign_Duration_Days,
    Conversion_Rank         AS [Conversion Rank],
    CAC_Efficiency_Rank     AS [CAC Efficiency Rank],
    Revenue_Rank            AS [Revenue Rank],
    Volume_Rank             AS [Volume Rank],
    Overall_Score           AS [Overall Performance Score],

    -- Final verdict
    CASE
        WHEN Overall_Score = (SELECT MIN(Overall_Score) FROM Channel_Ranked)
            THEN '🏆 BEST OVERALL CHANNEL'
        WHEN ROI_Pct = (SELECT MAX(ROI_Pct) FROM Channel_Summary)
            THEN '💰 HIGHEST ROI'
        WHEN Avg_CAC = (SELECT MIN(Avg_CAC) FROM Channel_Summary)
            THEN '⚡ MOST EFFICIENT (Lowest CAC)'
        WHEN Total_Revenue = (SELECT MAX(Total_Revenue) FROM Channel_Summary)
            THEN '📈 HIGHEST REVENUE'
        WHEN Conversion_Rate_Pct = (SELECT MAX(Conversion_Rate_Pct) FROM Channel_Summary)
            THEN '🎯 BEST CONVERSION RATE'
        ELSE '📊 AVERAGE PERFORMER'
    END                     AS Channel_Verdict

FROM Channel_Ranked
ORDER BY Overall_Score;
GO


-- ============================================================
-- BONUS: EXECUTIVE SUMMARY VIEW
-- One query that shows all 5 KPIs together for dashboards
-- ============================================================

SELECT
    'Top Customer Revenue'          AS KPI,
    CAST(MAX(f.Net_Amount) AS VARCHAR) AS Value,
    'Highest single customer revenue' AS Description
FROM dbo.Fact_Sales f

UNION ALL

SELECT
    'MoM Growth (Latest Month)',
    CAST(
        ROUND(
            (SUM(CASE WHEN d.Month_Year = FORMAT(GETDATE(),'MMM-yyyy')
                       THEN f.Net_Amount ELSE 0 END)
           - SUM(CASE WHEN d.[Month] = MONTH(GETDATE()) - 1
                       THEN f.Net_Amount ELSE 0 END))
          / NULLIF(SUM(CASE WHEN d.[Month] = MONTH(GETDATE()) - 1
                             THEN f.Net_Amount ELSE 0 END), 0) * 100
        , 2) AS VARCHAR) + '%',
    'Revenue growth vs previous month'
FROM dbo.Fact_Sales f
JOIN dbo.Dim_Date d ON f.Date_Key = d.Date_Key

UNION ALL

SELECT
    'Total Stockout Products',
    CAST(COUNT(DISTINCT Product_SK) AS VARCHAR),
    'Products currently below reorder level'
FROM dbo.Fact_Inventory
WHERE Stockout_Flag = 1

UNION ALL

SELECT
    'Best Marketing Channel ROI',
    CAST(
        ROUND(MAX((Revenue_Generated - Spend_Amount)
               / NULLIF(Spend_Amount, 0) * 100), 2
        ) AS VARCHAR) + '%',
    'Highest ROI across all marketing channels'
FROM dbo.Fact_Marketing

UNION ALL

SELECT
    'Overall Return Rate',
    CAST(
        ROUND(
            CAST(SUM(CASE WHEN Return_Flag = 1 THEN 1 ELSE 0 END) AS FLOAT)
            / NULLIF(COUNT(*), 0) * 100
        , 2) AS VARCHAR) + '%',
    'Percentage of orders returned'
FROM dbo.Fact_Sales;
GO

-- ============================================================
-- END OF PHASE 3
-- ============================================================
