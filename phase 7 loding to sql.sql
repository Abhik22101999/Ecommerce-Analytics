# These are SQL queries to run in SSMS
# They are printed here for your reference

sql_queries = """
-- ============================================================
-- PHASE 7: VERIFY PREDICTION TABLES IN SQL SERVER
-- ============================================================
USE EcommerceFieldproject;
GO

-- 1. Check all 3 tables exist and have data
SELECT 'Pred_Forecast' AS Table_Name, COUNT(*) AS Row_Count FROM dbo.Pred_Forecast
UNION ALL
SELECT 'Pred_Churn',   COUNT(*) FROM dbo.Pred_Churn
UNION ALL
SELECT 'Pred_Return',  COUNT(*) FROM dbo.Pred_Return;

-- 2. View Forecast Table
SELECT * FROM dbo.Pred_Forecast;

-- 3. View High Risk Churn Customers
SELECT TOP 20
    Customer_ID,
    Region,
    Loyalty_Tier,
    CLV,
    Churn_Probability,
    Churn_Risk_Label
FROM dbo.Pred_Churn
WHERE Churn_Risk_Label = 'High'
ORDER BY Churn_Probability DESC;

-- 4. View High Risk Return Orders
SELECT TOP 20
    Order_ID,
    Customer_Key,
    Product_Key,
    Net_Amount,
    Return_Risk_Score,
    Return_Risk_Label
FROM dbo.Pred_Return
WHERE Return_Risk_Label = 'High'
ORDER BY Return_Risk_Score DESC;

-- 5. Summary: Risk Label Distribution (Churn)
SELECT
    Churn_Risk_Label,
    COUNT(*)                        AS Customer_Count,
    ROUND(AVG(Churn_Probability)*100, 2) AS Avg_Churn_Prob_Pct
FROM dbo.Pred_Churn
GROUP BY Churn_Risk_Label
ORDER BY Avg_Churn_Prob_Pct DESC;

-- 6. Summary: Risk Label Distribution (Return)
SELECT
    Return_Risk_Label,
    COUNT(*)                            AS Order_Count,
    ROUND(AVG(Return_Risk_Score)*100,2) AS Avg_Risk_Score_Pct
FROM dbo.Pred_Return
GROUP BY Return_Risk_Label
ORDER BY Avg_Risk_Score_Pct DESC;

-- 7. High Risk Customers joined with Dim_Customer
SELECT
    c.Customer_ID,
    c.Region,
    c.Loyalty_Tier,
    p.Churn_Probability,
    p.Churn_Risk_Label
FROM dbo.Pred_Churn  p
JOIN dbo.Dim_Customer c ON p.Customer_Key = c.Customer_Key
WHERE p.Churn_Risk_Label = 'High'
  AND c.Is_Current = 1
ORDER BY p.Churn_Probability DESC;

-- 8. High Return Risk Orders joined with product info
SELECT
    r.Order_ID,
    pr.Category,
    pr.Brand,
    r.Net_Amount,
    r.Return_Risk_Score,
    r.Return_Risk_Label
FROM dbo.Pred_Return  r
JOIN dbo.Dim_Product  pr ON r.Product_Key = pr.Product_SK
WHERE r.Return_Risk_Label = 'High'
ORDER BY r.Return_Risk_Score DESC;
"""

print(sql_queries)