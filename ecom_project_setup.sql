/* =====================================================================
   E-COMMERCE SQL PROJECT - DATA SETUP  (SQL Server 2012 or newer, SSMS)
   Run the WHOLE script once (F5). It takes about 10-30 seconds.
   Creates database EcomProject with 6 messy raw tables.
   Raw tables are preserved by 02_cleaning.sql, which creates cleaned copies.
   Run this setup script only when you intend to rebuild the synthetic dataset.
   ===================================================================== */

IF DB_ID('EcomProject') IS NULL CREATE DATABASE EcomProject;
GO
USE EcomProject;
GO

IF OBJECT_ID('dbo.returns','U')     IS NOT NULL DROP TABLE dbo.returns;
IF OBJECT_ID('dbo.payments','U')    IS NOT NULL DROP TABLE dbo.payments;
IF OBJECT_ID('dbo.order_items','U') IS NOT NULL DROP TABLE dbo.order_items;
IF OBJECT_ID('dbo.orders','U')      IS NOT NULL DROP TABLE dbo.orders;
IF OBJECT_ID('dbo.products','U')    IS NOT NULL DROP TABLE dbo.products;
IF OBJECT_ID('dbo.customers','U')   IS NOT NULL DROP TABLE dbo.customers;

CREATE TABLE dbo.customers   (customer_id INT, customer_name VARCHAR(100), email VARCHAR(100), city VARCHAR(50), signup_date VARCHAR(20));
CREATE TABLE dbo.products    (product_id INT, product_name VARCHAR(100), category VARCHAR(50), price DECIMAL(10,2));
CREATE TABLE dbo.orders      (order_id INT, customer_id INT, order_date VARCHAR(20), order_status VARCHAR(20));
CREATE TABLE dbo.order_items (order_item_id INT, order_id INT, product_id INT, quantity INT, unit_price DECIMAL(10,2));
CREATE TABLE dbo.payments    (payment_id INT, order_id INT, payment_method VARCHAR(30), payment_status VARCHAR(20), amount DECIMAL(12,2));
CREATE TABLE dbo.returns     (return_id INT, order_id INT, return_reason VARCHAR(50), return_date DATE);
GO

/* ---------- helper tables ---------- */
IF OBJECT_ID('tempdb..#nums')   IS NOT NULL DROP TABLE #nums;
IF OBJECT_ID('tempdb..#fn')     IS NOT NULL DROP TABLE #fn;
IF OBJECT_ID('tempdb..#ln')     IS NOT NULL DROP TABLE #ln;
IF OBJECT_ID('tempdb..#city')   IS NOT NULL DROP TABLE #city;
IF OBJECT_ID('tempdb..#c')      IS NOT NULL DROP TABLE #c;
IF OBJECT_ID('tempdb..#o')      IS NOT NULL DROP TABLE #o;
IF OBJECT_ID('tempdb..#ord')    IS NOT NULL DROP TABLE #ord;
IF OBJECT_ID('tempdb..#oi_raw') IS NOT NULL DROP TABLE #oi_raw;

SELECT TOP (40000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
INTO #nums
FROM sys.all_objects a CROSS JOIN sys.all_objects b;

CREATE TABLE #fn (id INT, v VARCHAR(20));
INSERT INTO #fn VALUES (0,'Aarav'),(1,'Priya'),(2,'Rohan'),(3,'Sneha'),(4,'Vikram'),(5,'Anjali'),(6,'Rahul'),(7,'Neha'),(8,'Amit'),(9,'Pooja'),
 (10,'Karan'),(11,'Divya'),(12,'Arjun'),(13,'Kavya'),(14,'Mohit'),(15,'Ritu'),(16,'Sandeep'),(17,'Meera'),(18,'Nikhil'),(19,'Isha');

CREATE TABLE #ln (id INT, v VARCHAR(20));
INSERT INTO #ln VALUES (0,'Sharma'),(1,'Verma'),(2,'Gupta'),(3,'Singh'),(4,'Yadav'),(5,'Mishra'),(6,'Tiwari'),(7,'Agarwal'),(8,'Jain'),(9,'Khan'),
 (10,'Patel'),(11,'Reddy'),(12,'Nair'),(13,'Das'),(14,'Mehta'),(15,'Kapoor'),(16,'Chauhan'),(17,'Pandey'),(18,'Joshi'),(19,'Bansal');

CREATE TABLE #city (id INT, v VARCHAR(20), alias VARCHAR(20));
INSERT INTO #city VALUES (0,'Delhi','New Delhi'),(1,'Noida','Noida'),(2,'Gurugram','Gurgaon'),(3,'Mumbai','Bombay'),(4,'Bengaluru','Bangalore'),
 (5,'Pune','Poona'),(6,'Hyderabad','Hyderabad'),(7,'Lucknow','Lucknow'),(8,'Jaipur','Jaipur'),(9,'Kolkata','Calcutta');

/* ---------- CUSTOMERS (5000 + duplicates) ---------- */
SELECT n AS customer_id,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r1,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r2,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r3,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r4,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r5,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r6
INTO #c
FROM #nums WHERE n <= 5000;

INSERT INTO dbo.customers (customer_id, customer_name, email, city, signup_date)
SELECT c.customer_id,
       f.v + ' ' + l.v,
       CASE WHEN c.r3 % 100 < 7 THEN NULL
            ELSE LOWER(f.v + '.' + l.v) + CAST(c.customer_id AS VARCHAR(10)) + '@'
                 + CASE c.r4 % 3 WHEN 0 THEN 'gmail.com' WHEN 1 THEN 'yahoo.com' ELSE 'outlook.com' END
       END,
       CASE WHEN c.r5 % 100 < 5  THEN NULL
            WHEN c.r5 % 100 < 15 THEN LOWER(ct.v)
            WHEN c.r5 % 100 < 22 THEN UPPER(ct.v)
            WHEN c.r5 % 100 < 30 THEN ct.alias
            WHEN c.r5 % 100 < 38 THEN ' ' + ct.v + ' '
            ELSE ct.v END,
       CASE c.r6 % 3 WHEN 0 THEN CONVERT(VARCHAR(20), x.d, 23)
                     WHEN 1 THEN CONVERT(VARCHAR(20), x.d, 103)
                     ELSE CONVERT(VARCHAR(20), x.d, 106) END
FROM #c c
JOIN #fn   f  ON f.id  = c.r1 % 20
JOIN #ln   l  ON l.id  = c.r2 % 20
JOIN #city ct ON ct.id = CASE WHEN (c.r5 / 100) % 100 < 30 THEN (c.r5 / 100) % 3 ELSE (c.r5 / 100) % 10 END
CROSS APPLY (SELECT DATEADD(DAY, (c.r6 / 3) % 500, CAST('2024-07-01' AS DATE)) AS d) x;

INSERT INTO dbo.customers SELECT TOP (120) * FROM dbo.customers ORDER BY NEWID();   -- duplicate customers

/* ---------- PRODUCTS (42) ---------- */
INSERT INTO dbo.products (product_id, product_name, category, price) VALUES
(1,'Wireless Earbuds','Electronics',1999),(2,'Bluetooth Speaker','Electronics',2499),(3,'Smartwatch','Electronics',3999),
(4,'Power Bank','Electronics',1299),(5,'USB-C Cable','Electronics',299),(6,'Webcam','Electronics',2199),(7,'Mechanical Keyboard','Electronics',3499),
(8,'Men T-Shirt','Fashion',599),(9,'Women Kurti','Fashion',899),(10,'Denim Jeans','Fashion',1599),(11,'Running Shoes','Fashion',2799),
(12,'Leather Wallet','Fashion',749),(13,'Sunglasses','Fashion',1199),(14,'Backpack','Fashion',1499),
(15,'Air Fryer','Home & Kitchen',5999),(16,'Mixer Grinder','Home & Kitchen',3299),(17,'Non-stick Pan Set','Home & Kitchen',1899),
(18,'Bedsheet Set','Home & Kitchen',1299),(19,'LED Desk Lamp','Home & Kitchen',899),(20,'Water Bottle','Home & Kitchen',499),(21,'Storage Containers','Home & Kitchen',699),
(22,'Face Wash','Beauty',249),(23,'Sunscreen SPF50','Beauty',449),(24,'Hair Serum','Beauty',599),(25,'Lipstick','Beauty',399),
(26,'Perfume','Beauty',1599),(27,'Moisturizer','Beauty',549),(28,'Beard Trimmer','Beauty',1699),
(29,'Data Analytics Handbook','Books',599),(30,'SQL Made Easy','Books',449),(31,'Atomic Habits','Books',399),(32,'Rich Dad Poor Dad','Books',299),
(33,'Python Crash Course','Books',699),(34,'Wings of Fire','Books',249),(35,'Excel for Business','Books',499),
(36,'Basmati Rice 5kg','Grocery',649),(37,'Almonds 500g','Grocery',549),(38,'Green Tea Box','Grocery',349),(39,'Olive Oil 1L','Grocery',799),
(40,'Protein Bar Pack','Grocery',899),(41,'Peanut Butter','Grocery',399),(42,'Masala Oats','Grocery',199);

/* ---------- ORDERS (30000 + duplicates) ---------- */
SELECT n AS order_id,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r1,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r2,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r3,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r4,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r5,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r6,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r7,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r8,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS r9
INTO #o
FROM #nums WHERE n <= 30000;

SELECT o.order_id,
       CASE WHEN o.r1 % 1000 < 5  THEN NULL
            WHEN o.r1 % 1000 < 15 THEN 6000 + (o.r2 % 900)       -- customer that does not exist
            WHEN o.r5 % 100 < 40  THEN 1 + (o.r2 % 800)          -- loyal customers
            ELSE 1 + (o.r2 % 5000) END AS customer_id,
       DATEADD(DAY, o.r3 % 700, CAST('2025-01-01' AS DATE)) AS d,
       CASE WHEN o.r4 % 100 < 72 THEN 'Delivered'
            WHEN o.r4 % 100 < 80 THEN 'Shipped'
            WHEN o.r4 % 100 < 85 THEN 'Pending'
            WHEN o.r4 % 100 < 95 THEN 'Cancelled'
            ELSE 'Returned' END AS status,
       o.r1, o.r2, o.r3, o.r4, o.r5, o.r6, o.r7, o.r8, o.r9
INTO #ord
FROM #o o;

UPDATE #ord SET status = 'Delivered' WHERE status IN ('Shipped','Pending') AND d < CAST('2026-11-15' AS DATE);

INSERT INTO dbo.orders (order_id, customer_id, order_date, order_status)
SELECT order_id, customer_id,
       CASE WHEN r6 % 100 < 1 THEN NULL
            WHEN r6 % 3 = 0 THEN CONVERT(VARCHAR(20), d, 23)
            WHEN r6 % 3 = 1 THEN CONVERT(VARCHAR(20), d, 103)
            ELSE CONVERT(VARCHAR(20), d, 106) END,
       CASE WHEN r7 % 100 < 6  THEN LOWER(status)
            WHEN r7 % 100 < 9  THEN UPPER(status)
            WHEN status = 'Cancelled' AND r7 % 100 < 20 THEN 'Canceled'
            ELSE status END
FROM #ord;

INSERT INTO dbo.orders SELECT TOP (300) * FROM dbo.orders ORDER BY NEWID();         -- duplicate orders

/* ---------- ORDER ITEMS (about 49,500) ---------- */
SELECT ROW_NUMBER() OVER (ORDER BY o.order_id, kk.n) AS order_item_id,
       o.order_id,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS p1,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS p2,
       ABS(CAST(CHECKSUM(NEWID()) AS BIGINT)) AS q
INTO #oi_raw
FROM #ord o
JOIN (VALUES (1),(2),(3)) AS kk(n)
  ON kk.n = 1 OR (kk.n = 2 AND o.r8 % 100 < 50) OR (kk.n = 3 AND o.r8 % 100 < 15);

INSERT INTO dbo.order_items (order_item_id, order_id, product_id, quantity, unit_price)
SELECT r.order_item_id, r.order_id, p.product_id, 1 + (r.q % 4), p.price
FROM #oi_raw r
JOIN dbo.products p
  ON p.product_id = CASE WHEN r.p1 % 100 < 45 THEN 1 + (r.p2 % 12) ELSE 1 + (r.p2 % 42) END;

/* ---------- PAYMENTS (about 99% of orders) ---------- */
INSERT INTO dbo.payments (payment_id, order_id, payment_method, payment_status, amount)
SELECT ROW_NUMBER() OVER (ORDER BY o.order_id),
       o.order_id,
       CASE WHEN o.r7 % 100 < 40 THEN 'UPI'
            WHEN o.r7 % 100 < 60 THEN 'Credit Card'
            WHEN o.r7 % 100 < 72 THEN 'Debit Card'
            WHEN o.r7 % 100 < 90 THEN 'COD'
            ELSE 'Net Banking' END,
       CASE WHEN o.status = 'Cancelled' THEN CASE WHEN o.r9 % 2 = 0 THEN 'Refunded' ELSE 'Failed' END
            WHEN o.status = 'Returned'  THEN 'Refunded'
            WHEN o.status = 'Pending'   THEN 'Pending'
            ELSE 'Success' END,
       a.amt
FROM #ord o
JOIN (SELECT order_id, SUM(quantity * unit_price) AS amt FROM dbo.order_items GROUP BY order_id) a
  ON a.order_id = o.order_id
WHERE o.r9 % 100 >= 1;

/* ---------- RETURNS ---------- */
INSERT INTO dbo.returns (return_id, order_id, return_reason, return_date)
SELECT ROW_NUMBER() OVER (ORDER BY order_id),
       order_id,
       CASE r2 % 5 WHEN 0 THEN 'Damaged product' WHEN 1 THEN 'Wrong item' WHEN 2 THEN 'Size issue'
                   WHEN 3 THEN 'Not as described' ELSE 'Late delivery' END,
       DATEADD(DAY, 3 + (r3 % 12), d)
FROM #ord
WHERE status = 'Returned';

/* ---------- inject real-world mess ---------- */
UPDATE dbo.order_items SET quantity = NULL WHERE order_item_id % 400 = 0;
UPDATE dbo.order_items SET quantity = -1   WHERE order_item_id % 700 = 0 AND quantity IS NOT NULL;

UPDATE dbo.products SET category = LOWER(category) WHERE product_id % 9 = 0;
UPDATE dbo.products SET category = 'Home and Kitchen' WHERE product_id IN (16,18,20);
UPDATE dbo.products SET price = NULL WHERE product_id = 5;

UPDATE dbo.payments SET payment_method = 'upi'              WHERE payment_method = 'UPI'  AND payment_id % 7 = 0;
UPDATE dbo.payments SET payment_method = 'Cash on Delivery' WHERE payment_method = 'COD'  AND payment_id % 3 = 0;
UPDATE dbo.payments SET payment_method = 'Credit card'      WHERE payment_method = 'Credit Card' AND payment_id % 5 = 0;
UPDATE dbo.payments SET amount = amount * 0.9               WHERE payment_id % 150 = 0;

UPDATE dbo.returns SET return_reason = 'damaged' WHERE return_id % 6 = 0;
GO

/* ---------- check ---------- */
SELECT 'customers' AS tbl, COUNT(*) AS row_count FROM dbo.customers
UNION ALL SELECT 'products',    COUNT(*) FROM dbo.products
UNION ALL SELECT 'orders',      COUNT(*) FROM dbo.orders
UNION ALL SELECT 'order_items', COUNT(*) FROM dbo.order_items
UNION ALL SELECT 'payments',    COUNT(*) FROM dbo.payments
UNION ALL SELECT 'returns',     COUNT(*) FROM dbo.returns;
