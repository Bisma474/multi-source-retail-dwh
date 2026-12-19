-- ============================================================================
-- Docker T-SQL ETL Load Script for DW_Northwind
-- Mirrors the SSIS ETL pipeline (ssis/01_staging + ssis/02_warehouse_load)
-- so containerized environments can populate DW_Northwind end-to-end.
-- ============================================================================
USE [DW_Northwind];
GO

-- 1. CustomerContactCategory (Standardized Gender: Male / Female / Unknown)
INSERT INTO dbo.CustomerContactCategory (Gender)
SELECT v.Gender
FROM (VALUES ('Female'), ('Male'), ('Unknown')) AS v(Gender)
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.CustomerContactCategory c WHERE c.Gender = v.Gender
);
GO

-- 2. Category (Deduplicated across Source1 and Source2)
;WITH AllCategories AS (
    SELECT CategoryID, CategoryName FROM Northwind_Source1.dbo.Categories
    UNION
    SELECT CategoryID, CategoryName FROM Northwind_Source2.dbo.Categories
),
DedupCategories AS (
    SELECT CategoryID, MAX(CategoryName) AS CategoryName
    FROM AllCategories
    GROUP BY CategoryID
)
INSERT INTO dbo.Category (CategoryKey, CategoryName)
SELECT d.CategoryID, d.CategoryName
FROM DedupCategories d
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.Category c WHERE c.CategoryKey = d.CategoryID
);
GO

-- 3. Product (Business key + FK to Category)
;WITH AllProducts AS (
    SELECT ProductID, ProductName, CategoryID FROM Northwind_Source1.dbo.Products
    UNION
    SELECT ProductID, ProductName, CategoryID FROM Northwind_Source2.dbo.Products
),
DedupProducts AS (
    SELECT ProductID, MAX(ProductName) AS ProductName, MAX(CategoryID) AS CategoryID
    FROM AllProducts
    GROUP BY ProductID
)
INSERT INTO dbo.Product (ProductKey, ProductName, CategoryKey)
SELECT p.ProductID, p.ProductName, p.CategoryID
FROM DedupProducts p
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.Product dp WHERE dp.ProductKey = p.ProductID
);
GO

-- 4. Supplier (Business key)
;WITH AllSuppliers AS (
    SELECT SupplierID, CompanyName FROM Northwind_Source1.dbo.Suppliers
    UNION
    SELECT SupplierID, CompanyName FROM Northwind_Source2.dbo.Suppliers
),
DedupSuppliers AS (
    SELECT SupplierID, MAX(CompanyName) AS CompanyName
    FROM AllSuppliers
    GROUP BY SupplierID
)
INSERT INTO dbo.Supplier (SupplierKey, CompanyName)
SELECT s.SupplierID, s.CompanyName
FROM DedupSuppliers s
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.Supplier ds WHERE ds.SupplierKey = s.SupplierID
);
GO

-- 5. Shipper (Business key)
;WITH AllShippers AS (
    SELECT ShipperID, CompanyName FROM Northwind_Source1.dbo.Shippers
    UNION
    SELECT ShipperID, CompanyName FROM Northwind_Source2.dbo.Shippers
),
DedupShippers AS (
    SELECT ShipperID, MAX(CompanyName) AS CompanyName
    FROM AllShippers
    GROUP BY ShipperID
)
INSERT INTO dbo.Shipper (ShipperKey, CompanyName)
SELECT s.ShipperID, s.CompanyName
FROM DedupShippers s
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.Shipper ds WHERE ds.ShipperKey = s.ShipperID
);
GO

-- 6. EmployeeCity (Surrogate key IDENTITY)
;WITH AllCities AS (
    SELECT DISTINCT COALESCE(City, 'Unknown') AS City, COALESCE(Country, 'Unknown') AS Country
    FROM Northwind_Source1.dbo.Employees
    UNION
    SELECT DISTINCT COALESCE(City, 'Unknown') AS City, COALESCE(Country, 'Unknown') AS Country
    FROM Northwind_Source2.dbo.Employees
)
INSERT INTO dbo.EmployeeCity (City, Country)
SELECT ac.City, ac.Country
FROM AllCities ac
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.EmployeeCity ec WHERE ec.City = ac.City AND ec.Country = ac.Country
);
GO

-- 7. Employee (Business key + FK to EmployeeCity)
;WITH AllEmployees AS (
    SELECT EmployeeID, FirstName, LastName, Title, BirthDate, HireDate, Address,
           COALESCE(City, 'Unknown') AS City, COALESCE(Country, 'Unknown') AS Country
    FROM Northwind_Source1.dbo.Employees
    UNION ALL
    SELECT EmployeeID, FirstName, LastName, Title, BirthDate, HireDate, Address,
           COALESCE(City, 'Unknown') AS City, COALESCE(Country, 'Unknown') AS Country
    FROM Northwind_Source2.dbo.Employees
),
DedupEmployees AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY EmployeeID ORDER BY HireDate DESC) AS rn
    FROM AllEmployees
)
INSERT INTO dbo.Employee (EmployeeKey, FirstName, LastName, Title, BirthDate, HireDate, Address, EmpCityKey)
SELECT de.EmployeeID, de.FirstName, de.LastName, de.Title, de.BirthDate, de.HireDate, de.Address, ec.EmpCityKey
FROM DedupEmployees de
JOIN dbo.EmployeeCity ec ON ec.City = de.City AND ec.Country = de.Country
WHERE de.rn = 1
  AND NOT EXISTS (SELECT 1 FROM dbo.Employee e WHERE e.EmployeeKey = de.EmployeeID);
GO

-- 8. Customer (Surrogate PK + Unique CustomerID + Standardized Gender FK)
;WITH GenderLookup AS (
    SELECT LTRIM(RTRIM(ContactName)) AS ContactName, Gender FROM (VALUES
        ('Sara Khan', 'Female'), ('Omar Ali', 'Male'), ('Lena Smith', 'Female'),
        ('James Brown', 'Male'), ('Carlos Ruiz', 'Male'), ('Anna Muller', 'Female'),
        ('Mei Lin', 'Female'), ('David Lee', 'Male'), ('Fatima Noor', 'Female'),
        ('Liam O''Connor', 'Male'), ('Pedro Alvarez', 'Male'), ('Sara Park', 'Female'),
        ('Ayesha Khan', 'Female'), ('Marco Pereira', 'Male'), ('Helga Meier', 'Female'),
        ('Mohamed Hassan', 'Male'), ('Liam Smith', 'Male'), ('Rico Tan', 'Male'),
        ('Nora Svensson', 'Female')
    ) AS g(ContactName, Gender)
),
AllCustomers AS (
    SELECT CustomerID, CompanyName, ContactName FROM Northwind_Source1.dbo.Customers
    UNION ALL
    SELECT CustomerID, CompanyName, ContactName FROM Northwind_Source2.dbo.Customers
),
DedupCustomers AS (
    SELECT CustomerID, MAX(CompanyName) AS CompanyName, MAX(ContactName) AS ContactName
    FROM AllCustomers
    GROUP BY CustomerID
)
INSERT INTO dbo.Customer (CustomerID, CompanyName, ContactName, CustomerCategKey)
SELECT dc.CustomerID,
       dc.CompanyName,
       dc.ContactName,
       ccc.CustomerCategKey
FROM DedupCustomers dc
LEFT JOIN GenderLookup gl ON LTRIM(RTRIM(dc.ContactName)) = gl.ContactName
JOIN dbo.CustomerContactCategory ccc ON ccc.Gender = COALESCE(gl.Gender, 'Unknown')
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.Customer c WHERE c.CustomerID = dc.CustomerID
);
GO

-- 9. Time (Continuous calendar from min OrderDate to max OrderDate)
DECLARE @MinDate DATE, @MaxDate DATE;
SELECT @MinDate = MIN(OrderDate), @MaxDate = MAX(OrderDate)
FROM (
    SELECT OrderDate FROM Northwind_Source1.dbo.Orders
    UNION ALL
    SELECT OrderDate FROM Northwind_Source2.dbo.Orders
) d;

;WITH DateSeq AS (
    SELECT @MinDate AS [Date]
    UNION ALL
    SELECT DATEADD(DAY, 1, [Date])
    FROM DateSeq
    WHERE [Date] < @MaxDate
)
INSERT INTO dbo.Time (TimeKey, [Date], DayNbWeek, DayNbMonth, DayNbYear, MonthName, Quarter, [Year])
SELECT YEAR([Date]) * 10000 + MONTH([Date]) * 100 + DAY([Date]) AS TimeKey,
       [Date],
       DATEPART(WEEKDAY, [Date]),
       DAY([Date]),
       DATEPART(DAYOFYEAR, [Date]),
       DATENAME(MONTH, [Date]),
       DATEPART(QUARTER, [Date]),
       YEAR([Date])
FROM DateSeq ds
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.Time t WHERE t.TimeKey = YEAR(ds.[Date]) * 10000 + MONTH(ds.[Date]) * 100 + DAY(ds.[Date])
)
OPTION (MAXRECURSION 0);
GO

-- 10. Sales Fact Table (Grain: Order Line Item)
IF NOT EXISTS (SELECT 1 FROM dbo.Sales)
BEGIN
    ;WITH AllOrders AS (
        SELECT o.OrderID, o.CustomerID, o.EmployeeID, o.OrderDate, o.ShipVia,
               od.ProductID, od.UnitPrice, od.Quantity, od.Discount
        FROM Northwind_Source1.dbo.Orders o
        JOIN Northwind_Source1.dbo.OrderDetails od ON o.OrderID = od.OrderID
        UNION ALL
        SELECT o.OrderID, o.CustomerID, o.EmployeeID, o.OrderDate, o.ShipVia,
               od.ProductID, od.UnitPrice, od.Quantity, od.Discount
        FROM Northwind_Source2.dbo.Orders o
        JOIN Northwind_Source2.dbo.OrderDetails od ON o.OrderID = od.OrderID
    ),
    ProductSupplier AS (
        SELECT ProductID, MAX(SupplierID) AS SupplierID
        FROM (
            SELECT ProductID, SupplierID FROM Northwind_Source1.dbo.Products
            UNION ALL
            SELECT ProductID, SupplierID FROM Northwind_Source2.dbo.Products
        ) ps
        GROUP BY ProductID
    )
    INSERT INTO dbo.Sales (CustomerKey, EmployeeKey, OrderDateKey, ShipperKey, ProductKey, SupplierKey, UnitPrice, Quantity, SalesAmount)
    SELECT c.CustomerKey,
           ao.EmployeeID,
           YEAR(ao.OrderDate) * 10000 + MONTH(ao.OrderDate) * 100 + DAY(ao.OrderDate) AS OrderDateKey,
           ao.ShipVia,
           ao.ProductID,
           ps.SupplierID,
           ao.UnitPrice,
           ao.Quantity,
           CAST(ao.UnitPrice * ao.Quantity * (1.0 - COALESCE(ao.Discount, 0)) AS DECIMAL(18,2)) AS SalesAmount
    FROM AllOrders ao
    JOIN dbo.Customer c ON c.CustomerID = ao.CustomerID
    LEFT JOIN ProductSupplier ps ON ps.ProductID = ao.ProductID;
END;
GO
