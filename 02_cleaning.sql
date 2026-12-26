/* =====================================================================
   E-COMMERCE SQL PROJECT - 02 DATA CLEANING
   Database : EcomProject (SQL Server 2017+, because TRIM is used)
   Rule     : RAW TABLES ARE NEVER CHANGED. Each raw table is copied
              into a cleaned table; cleaning is performed on the copies.
   Re-runnable: old cleaned tables are dropped and recreated.
   ===================================================================== */
USE EcomProject;
GO

/* ---------------------------------------------------------------------
   1. PRODUCTS
   Problems: category spelling/case differences; one NULL price
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.products_clean','U') IS NOT NULL DROP TABLE dbo.products_clean;
SELECT * INTO dbo.products_clean FROM dbo.products;

UPDATE dbo.products_clean
SET category = CASE
        WHEN LOWER(TRIM(category)) IN ('home & kitchen','home and kitchen') THEN 'Home & Kitchen'
        ELSE UPPER(LEFT(TRIM(category),1)) + LOWER(SUBSTRING(TRIM(category),2,50))
    END;

/* Recover the missing product price from existing order-item history.
   In ecom_project_setup.sql, order_items are generated BEFORE product_id 5's
   products.price is set to NULL. Therefore its historical unit_price values
   still contain the original generated price, which is a valid source for
   this project's missing-price recovery. */

UPDATE p
SET price = (
    SELECT MAX(oi.unit_price)
    FROM dbo.order_items AS oi
    WHERE oi.product_id = p.product_id
)
FROM dbo.products_clean AS p
WHERE p.price IS NULL;

/* ---------------------------------------------------------------------
   2. CUSTOMERS
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.customers_cleaned','U') IS NOT NULL DROP TABLE dbo.customers_cleaned;
SELECT * INTO dbo.customers_cleaned FROM dbo.customers;

-- Keep one row per customer_id.
WITH customer_dedup AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY customer_id
               ORDER BY customer_id
           ) AS rn
    FROM dbo.customers_cleaned
)
DELETE FROM customer_dedup
WHERE rn > 1;

UPDATE dbo.customers_cleaned
SET email = 'Unknown'
WHERE email IS NULL;

UPDATE dbo.customers_cleaned
SET city = CASE
        WHEN city IS NULL THEN 'Unknown'
        WHEN LOWER(TRIM(city)) IN ('new delhi','delhi') THEN 'Delhi'
        WHEN LOWER(TRIM(city)) IN ('gurgaon','gurugram') THEN 'Gurugram'
        WHEN LOWER(TRIM(city)) IN ('bangalore','bengaluru') THEN 'Bengaluru'
        WHEN LOWER(TRIM(city)) IN ('bombay','mumbai') THEN 'Mumbai'
        WHEN LOWER(TRIM(city)) IN ('poona','pune') THEN 'Pune'
        WHEN LOWER(TRIM(city)) IN ('calcutta','kolkata') THEN 'Kolkata'
        WHEN LOWER(TRIM(city)) = 'hyderabad' THEN 'Hyderabad'
        WHEN LOWER(TRIM(city)) = 'noida' THEN 'Noida'
        WHEN LOWER(TRIM(city)) = 'lucknow' THEN 'Lucknow'
        WHEN LOWER(TRIM(city)) = 'jaipur' THEN 'Jaipur'
        ELSE TRIM(city)
    END;

ALTER TABLE dbo.customers_cleaned ADD signup_date_new DATE;
GO

UPDATE dbo.customers_cleaned
SET signup_date_new = CASE
        WHEN signup_date LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
            THEN TRY_CONVERT(date, signup_date, 23)
        WHEN signup_date LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
            THEN TRY_CONVERT(date, signup_date, 103)
        ELSE TRY_CONVERT(date, signup_date, 106)
    END;

ALTER TABLE dbo.customers_cleaned DROP COLUMN signup_date;
EXEC sp_rename 'dbo.customers_cleaned.signup_date_new', 'signup_date', 'COLUMN';
GO

/* ---------------------------------------------------------------------
   3. ORDERS
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.order_clean','U') IS NOT NULL DROP TABLE dbo.order_clean;
SELECT * INTO dbo.order_clean FROM dbo.orders;

WITH order_dedup AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY order_id
               ORDER BY order_id
           ) AS rn
    FROM dbo.order_clean
)
DELETE FROM order_dedup
WHERE rn > 1;

ALTER TABLE dbo.order_clean ADD order_date_new DATE;
GO

UPDATE dbo.order_clean
SET order_date_new = CASE
        WHEN order_date LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
            THEN TRY_CONVERT(date, order_date, 23)
        WHEN order_date LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'
            THEN TRY_CONVERT(date, order_date, 103)
        ELSE TRY_CONVERT(date, order_date, 106)
    END;

ALTER TABLE dbo.order_clean DROP COLUMN order_date;
EXEC sp_rename 'dbo.order_clean.order_date_new', 'order_date', 'COLUMN';
GO

UPDATE dbo.order_clean
SET order_status = CASE
        WHEN LOWER(TRIM(order_status)) = 'pending' THEN 'Pending'
        WHEN LOWER(TRIM(order_status)) = 'returned' THEN 'Returned'
        WHEN LOWER(TRIM(order_status)) = 'shipped' THEN 'Shipped'
        WHEN LOWER(TRIM(order_status)) IN ('canceled','cancelled') THEN 'Cancelled'
        WHEN LOWER(TRIM(order_status)) = 'delivered' THEN 'Delivered'
        ELSE TRIM(order_status)
    END;

-- Keep orders even if customer_id is missing or unmatched.
ALTER TABLE dbo.order_clean ADD customer_flag VARCHAR(20);
GO

UPDATE dbo.order_clean
SET customer_flag = CASE
        WHEN customer_id IS NULL THEN 'No customer'
        WHEN NOT EXISTS (
            SELECT 1
            FROM dbo.customers_cleaned AS c
            WHERE c.customer_id = order_clean.customer_id
        ) THEN 'Customer not found'
        ELSE 'Valid'
    END;

/* ---------------------------------------------------------------------
   4. ORDER ITEMS
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.order_item_cleaned','U') IS NOT NULL DROP TABLE dbo.order_item_cleaned;
SELECT * INTO dbo.order_item_cleaned FROM dbo.order_items;

ALTER TABLE dbo.order_item_cleaned ADD quantity_clean INT;
GO

-- NULL, zero, and negative quantities are excluded from sales calculations.
UPDATE dbo.order_item_cleaned
SET quantity_clean = CASE WHEN quantity > 0 THEN quantity END;

/* ---------------------------------------------------------------------
   5. PAYMENTS
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.payments_clean','U') IS NOT NULL DROP TABLE dbo.payments_clean;
SELECT * INTO dbo.payments_clean FROM dbo.payments;

UPDATE dbo.payments_clean
SET payment_method = CASE
        WHEN LOWER(TRIM(payment_method)) = 'upi' THEN 'UPI'
        WHEN LOWER(TRIM(payment_method)) IN ('cod','cash on delivery') THEN 'COD'
        WHEN LOWER(TRIM(payment_method)) = 'credit card' THEN 'Credit Card'
        WHEN LOWER(TRIM(payment_method)) = 'debit card' THEN 'Debit Card'
        WHEN LOWER(TRIM(payment_method)) = 'net banking' THEN 'Net Banking'
        ELSE TRIM(payment_method)
    END;

/* ---------------------------------------------------------------------
   6. RETURNS
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.return_clean','U') IS NOT NULL DROP TABLE dbo.return_clean;
SELECT * INTO dbo.return_clean FROM dbo.returns;

UPDATE dbo.return_clean
SET return_reason = CASE
        WHEN LOWER(TRIM(return_reason)) IN ('damaged','damaged product')
            THEN 'Damaged product'
        ELSE TRIM(return_reason)
    END;
GO

/* ---------------------------------------------------------------------
   VALIDATION CHECKS
   Duplicate checks should return zero rows.
   --------------------------------------------------------------------- */
SELECT customer_id, COUNT(*) AS row_count
FROM dbo.customers_cleaned
GROUP BY customer_id
HAVING COUNT(*) > 1;

SELECT order_id, COUNT(*) AS row_count
FROM dbo.order_clean
GROUP BY order_id
HAVING COUNT(*) > 1;

SELECT DISTINCT city FROM dbo.customers_cleaned ORDER BY city;
SELECT DISTINCT order_status FROM dbo.order_clean ORDER BY order_status;
SELECT DISTINCT payment_method FROM dbo.payments_clean ORDER BY payment_method;
SELECT DISTINCT category FROM dbo.products_clean ORDER BY category;

SELECT MIN(signup_date) AS first_signup, MAX(signup_date) AS last_signup
FROM dbo.customers_cleaned;

SELECT MIN(order_date) AS first_order, MAX(order_date) AS last_order
FROM dbo.order_clean;
