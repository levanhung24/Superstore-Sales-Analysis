
--TẠO CẤU TRÚC BẢNG (SCHEMA DESIGN) 
CREATE TABLE Dim_Customers (
    Customer_ID NVARCHAR(20) PRIMARY KEY,
    Customer_Name NVARCHAR(255),
    Segment NVARCHAR(50)
);

CREATE TABLE Dim_Products (
    Product_ID NVARCHAR(50) PRIMARY KEY,
    Category NVARCHAR(100),
    Sub_Category NVARCHAR(100),
    Product_Name NVARCHAR(MAX)
);

CREATE TABLE Dim_Geography (
    Geo_ID INT IDENTITY(1,1) PRIMARY KEY,
    Country NVARCHAR(100),
    State NVARCHAR(100),
    City NVARCHAR(100),
    Region NVARCHAR(50),
    Market NVARCHAR(50)
);

CREATE TABLE Fact_Orders (
    Order_Line_ID INT IDENTITY(1,1) PRIMARY KEY,
    Order_ID NVARCHAR(50),
    Order_Date DATE,
    Ship_Date DATE,
    Ship_Mode NVARCHAR(50),
    Customer_ID NVARCHAR(20),
    Product_ID NVARCHAR(50),
    Geo_ID INT,
    Sales FLOAT,
    Quantity INT,
    Discount FLOAT,
    Profit FLOAT,
    Shipping_Cost FLOAT,
    FOREIGN KEY (Customer_ID) REFERENCES Dim_Customers(Customer_ID),
    FOREIGN KEY (Product_ID) REFERENCES Dim_Products(Product_ID),
    FOREIGN KEY (Geo_ID) REFERENCES Dim_Geography(Geo_ID)
);

--NẠP DỮ LIỆU (TRANSFORMATION) 
INSERT INTO Dim_Customers SELECT DISTINCT Customer_ID, Customer_Name, Segment FROM Staging_Orders;
INSERT INTO Dim_Products (Product_ID, Category, Sub_Category, Product_Name)
SELECT 
    Product_ID, 
    MAX(Category), 
    MAX(Sub_Category), 
    MAX(Product_Name) -- Lấy giá trị bất kỳ nếu có trùng lặp
FROM Staging_Orders
GROUP BY Product_ID;
INSERT INTO Dim_Geography (Country, State, City, Region, Market) SELECT DISTINCT Country, State, City, Region, Market FROM Staging_Orders;

INSERT INTO Fact_Orders (Order_ID, Order_Date, Ship_Date, Ship_Mode, Customer_ID, Product_ID, Geo_ID, Sales, Quantity, Discount, Profit, Shipping_Cost)
SELECT 
    f.Order_ID, f.Order_Date, f.Ship_Date, f.Ship_Mode, f.Customer_ID, f.Product_ID, g.Geo_ID, 
    f.Sales, f.Quantity, f.Discount, f.Profit, f.Shipping_Cost
FROM Staging_Orders f
JOIN Dim_Geography g ON f.Country = g.Country AND f.State = g.State AND f.City = g.City;

-- Tạo bảng tính toán RFM
DROP TABLE IF EXISTS RFM_Scores;

SELECT 
    Customer_ID,
    DATEDIFF(day, MAX(Order_Date), (SELECT MAX(Order_Date) FROM Fact_Orders)) AS Recency,
    COUNT(DISTINCT Order_ID) AS Frequency,
    SUM(Sales) AS Monetary
INTO RFM_Scores
FROM Fact_Orders
GROUP BY Customer_ID;

-- Xem kết quả
SELECT TOP 10 * FROM RFM_Scores ORDER BY Monetary DESC;



-- Phân loại sơ bộ khách hàng dựa trên F (số lần mua)
SELECT 
    Customer_ID,
    CASE 
        WHEN Frequency > 10 THEN 'Loyal Customer'
        WHEN Frequency BETWEEN 5 AND 10 THEN 'Potential'
        ELSE 'One-time Buyer'
    END AS Customer_Segment
FROM RFM_Scores;



-- Bảng phân tích lợi nhuận
DROP TABLE IF EXISTS Profit_Analysis;
SELECT 
    p.Category, p.Sub_Category, 
    g.Region, 
    SUM(f.Sales) AS Total_Sales, 
    SUM(f.Profit) AS Total_Profit,
    (SUM(f.Profit) / NULLIF(SUM(f.Sales), 0)) * 100 AS Profit_Margin_Percent
INTO Profit_Analysis
FROM Fact_Orders f
JOIN Dim_Products p ON f.Product_ID = p.Product_ID
JOIN Dim_Geography g ON f.Geo_ID = g.Geo_ID
GROUP BY p.Category, p.Sub_Category, g.Region;

-- Kiểm tra kết quả
SELECT * FROM Profit_Analysis ORDER BY Profit_Margin_Percent DESC;


-- Bảng phân tích vận chuyển
DROP TABLE IF EXISTS Shipping_Efficiency;

SELECT 
    Ship_Mode,
    AVG(DATEDIFF(day, Order_Date, Ship_Date)) AS Avg_Shipping_Days,
    COUNT(Order_ID) AS Total_Orders
INTO Shipping_Efficiency
FROM Fact_Orders
GROUP BY Ship_Mode;

-- Xem kết quả
SELECT * FROM Shipping_Efficiency ORDER BY Avg_Shipping_Days ASC;


-- Kiểm tra nhanh các bảng
SELECT 'Dim_Customers' AS TableName, COUNT(*) AS Total FROM Dim_Customers
UNION ALL
SELECT 'Dim_Products', COUNT(*) FROM Dim_Products
UNION ALL
SELECT 'Dim_Geography', COUNT(*) FROM Dim_Geography
UNION ALL
SELECT 'Fact_Orders', COUNT(*) FROM Fact_Orders
UNION ALL
SELECT 'RFM_Scores', COUNT(*) FROM RFM_Scores
UNION ALL
SELECT 'Profit_Analysis', COUNT(*) FROM Profit_Analysis
UNION ALL
SELECT 'Shipping_Efficiency', COUNT(*) FROM Shipping_Efficiency;