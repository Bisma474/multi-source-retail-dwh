-- ============================================================================
-- Data Quality & Analytical Validation Suite for DW_Northwind
-- ============================================================================
USE [DW_Northwind];
GO

-- 1. Table Row Count Summary
SELECT 'Category' AS TableName, COUNT(*) AS RowCount FROM dbo.Category
UNION ALL SELECT 'Product', COUNT(*) FROM dbo.Product
UNION ALL SELECT 'Supplier', COUNT(*) FROM dbo.Supplier
UNION ALL SELECT 'Shipper', COUNT(*) FROM dbo.Shipper
UNION ALL SELECT 'EmployeeCity', COUNT(*) FROM dbo.EmployeeCity
UNION ALL SELECT 'Employee', COUNT(*) FROM dbo.Employee
UNION ALL SELECT 'CustomerContactCategory', COUNT(*) FROM dbo.CustomerContactCategory
UNION ALL SELECT 'Customer', COUNT(*) FROM dbo.Customer
UNION ALL SELECT 'Time', COUNT(*) FROM dbo.Time
UNION ALL SELECT 'Sales (Fact)', COUNT(*) FROM dbo.Sales;
GO

-- 2. Source-to-Warehouse Reconciliation (Fact Grain = OrderDetails)
SELECT
    (SELECT COUNT(*) FROM Northwind_Source1.dbo.OrderDetails) AS Source1_OrderLines,
    (SELECT COUNT(*) FROM Northwind_Source2.dbo.OrderDetails) AS Source2_OrderLines,
    (SELECT COUNT(*) FROM Northwind_Source1.dbo.OrderDetails) +
    (SELECT COUNT(*) FROM Northwind_Source2.dbo.OrderDetails) AS Expected_Total_Lines,
    (SELECT COUNT(*) FROM dbo.Sales) AS DW_Sales_Rows;
GO

-- 3. Referential Integrity / Orphan Key Checks (Should all return 0)
SELECT
    SUM(CASE WHEN c.CustomerKey IS NULL THEN 1 ELSE 0 END) AS Orphan_Customers,
    SUM(CASE WHEN e.EmployeeKey IS NULL THEN 1 ELSE 0 END) AS Orphan_Employees,
    SUM(CASE WHEN t.TimeKey IS NULL THEN 1 ELSE 0 END) AS Orphan_TimeKeys,
    SUM(CASE WHEN p.ProductKey IS NULL THEN 1 ELSE 0 END) AS Orphan_Products
FROM dbo.Sales s
LEFT JOIN dbo.Customer c ON s.CustomerKey = c.CustomerKey
LEFT JOIN dbo.Employee e ON s.EmployeeKey = e.EmployeeKey
LEFT JOIN dbo.Time t ON s.OrderDateKey = t.TimeKey
LEFT JOIN dbo.Product p ON s.ProductKey = p.ProductKey;
GO

-- 4. Duplicate Business Key Check on Customer
SELECT CustomerID, COUNT(*) AS Occurrences
FROM dbo.Customer
GROUP BY CustomerID
HAVING COUNT(*) > 1;
GO

-- 5. Analytical Query: Revenue by Category
SELECT cat.CategoryName,
       COUNT(s.SalesKey) AS OrderLines,
       SUM(s.Quantity) AS TotalUnitsSold,
       SUM(s.SalesAmount) AS TotalRevenue
FROM dbo.Sales s
JOIN dbo.Product p ON s.ProductKey = p.ProductKey
JOIN dbo.Category cat ON p.CategoryKey = cat.CategoryKey
GROUP BY cat.CategoryName
ORDER BY TotalRevenue DESC;
GO

-- 6. Analytical Query: Revenue by Standardized Customer Gender
SELECT ccc.Gender,
       COUNT(DISTINCT s.CustomerKey) AS UniqueCustomers,
       SUM(s.SalesAmount) AS TotalRevenue
FROM dbo.Sales s
JOIN dbo.Customer c ON s.CustomerKey = c.CustomerKey
JOIN dbo.CustomerContactCategory ccc ON c.CustomerCategKey = ccc.CustomerCategKey
GROUP BY ccc.Gender
ORDER BY TotalRevenue DESC;
GO
