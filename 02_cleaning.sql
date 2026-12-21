/* =====================================================================
   E-COMMERCE SQL PROJECT - 02 DATA CLEANING
   Database : EcomProject (SQL Server 2017+, because of TRIM)
   Rule     : RAW TABLES ARE NEVER CHANGED. Every table is copied with
              SELECT INTO and cleaned in the *_clean / *_cleaned copy.
   The script can be run again and again (it drops old clean tables first).
   ===================================================================== */
USE EcomProject;
GO

/* ---------------------------------------------------------------------
   1. PRODUCTS
   Problems: category in different spellings / lowercase; 1 NULL price
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.products_clean','U') IS NOT NULL DROP TABLE dbo.products_clean;
SELECT * INTO dbo.products_clean FROM dbo.products;

-- One spelling for every category ('Home and Kitchen' -> 'Home & Kitchen', 'grocery' -> 'Grocery')
UPDATE dbo.products_clean
SET category = CASE
        WHEN LOWER(TRIM(category)) IN ('home & kitchen','home and kitchen') THEN 'Home & Kitchen'
        ELSE UPPER(LEFT(TRIM(category),1)) + LOWER(SUBSTRING(TRIM(category),2,50))
    END;

-- NULL price: take it from the price used in order_items (the price is the same for a product)
UPDATE p
SET price = (SELECT MAX(oi.unit_price) FROM dbo.order_items oi WHERE oi.product_id = p.product_id)
FROM dbo.products_clean p
WHERE p.price IS NULL;

/* ---------------------------------------------------------------------
   2. CUSTOMERS
   Problems: duplicate rows; NULL email; city spellings / spaces / NULL;
             signup_date is text in 3 formats
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.customers_cleaned','U') IS NOT NULL DROP TABLE dbo.customers_cleaned;
SELECT * INTO dbo.customers_cleaned FROM dbo.customers;

-- Duplicates: keep one row per customer_id (duplicates are exact copies)
WITH cte AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY customer_id) AS rn
    FROM dbo.customers_cleaned
)
DELETE FROM cte WHERE rn > 1;

-- NULL email: label it, do not guess
UPDATE dbo.customers_cleaned SET email = 'Unknown' WHERE email IS NULL;

-- City: one standard name per city (old names and spellings mapped), NULL -> 'Unknown'
UPDATE dbo.customers_cleaned
SET city = CASE
        WHEN city IS NULL THEN 'Unknown'
        WHEN LOWER(TRIM(city)) IN ('new delhi','delhi')        THEN 'Delhi'
        WHEN LOWER(TRIM(city)) IN ('gurgaon','gurugram')       THEN 'Gurugram'
        WHEN LOWER(TRIM(city)) IN ('bangalore','bengaluru')    THEN 'Bengaluru'
        WHEN LOWER(TRIM(city)) IN ('bombay','mumbai')          THEN 'Mumbai'
        WHEN LOWER(TRIM(city)) IN ('poona','pune')             THEN 'Pune'
        WHEN LOWER(TRIM(city)) IN ('calcutta','kolkata')       THEN 'Kolkata'
        WHEN LOWER(TRIM(city)) = 'hyderabad'                   THEN 'Hyderabad'
        WHEN LOWER(TRIM(city)) = 'noida'                       THEN 'Noida'
        WHEN LOWER(TRIM(city)) = 'lucknow'                     THEN 'Lucknow'
        WHEN LOWER(TRIM(city)) = 'jaipur'                      THEN 'Jaipur'
        ELSE TRIM(city)
    END;

-- signup_date: text (yyyy-mm-dd / dd/mm/yyyy / dd Mon yyyy) -> real DATE column
ALTER TABLE dbo.customers_cleaned ADD signup_date_new DATE;
GO
UPDATE dbo.customers_cleaned
SET signup_date_new = CASE
        WHEN signup_date LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'  THEN TRY_CONVERT(date, signup_date, 23)
        WHEN signup_date LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'  THEN TRY_CONVERT(date, signup_date, 103)
        ELSE TRY_CONVERT(date, signup_date, 106)
    END;

ALTER TABLE dbo.customers_cleaned DROP COLUMN signup_date;
EXEC sp_rename 'dbo.customers_cleaned.signup_date_new', 'signup_date', 'COLUMN';
GO

/* ---------------------------------------------------------------------
   3. ORDERS
   Problems: duplicate rows; order_date text in 3 formats (some NULL);
             order_status in mixed case and 'Canceled' vs 'Cancelled';
             NULL customer_id and customer_id that does not exist
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.order_clean','U') IS NOT NULL DROP TABLE dbo.order_clean;
SELECT * INTO dbo.order_clean FROM dbo.orders;

-- Duplicates: keep one row per order_id
WITH cte AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_id) AS rn
    FROM dbo.order_clean
)
DELETE FROM cte WHERE rn > 1;

-- order_date: text -> real DATE column (NULL stays NULL)
ALTER TABLE dbo.order_clean ADD order_date_new DATE;
GO
UPDATE dbo.order_clean
SET order_date_new = CASE
        WHEN order_date LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'  THEN TRY_CONVERT(date, order_date, 23)
        WHEN order_date LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]'  THEN TRY_CONVERT(date, order_date, 103)
        ELSE TRY_CONVERT(date, order_date, 106)
    END;

ALTER TABLE dbo.order_clean DROP COLUMN order_date;
EXEC sp_rename 'dbo.order_clean.order_date_new', 'order_date', 'COLUMN';
GO

-- order_status: one spelling for each status
UPDATE dbo.order_clean
SET order_status = CASE
        WHEN LOWER(TRIM(order_status)) = 'pending'                  THEN 'Pending'
        WHEN LOWER(TRIM(order_status)) = 'returned'                 THEN 'Returned'
        WHEN LOWER(TRIM(order_status)) = 'shipped'                  THEN 'Shipped'
        WHEN LOWER(TRIM(order_status)) IN ('canceled','cancelled')  THEN 'Cancelled'
        WHEN LOWER(TRIM(order_status)) = 'delivered'                THEN 'Delivered'
        ELSE TRIM(order_status)
    END;

-- customer_id is a number, so a NULL cannot be filled. We keep the order (it is a real sale)
-- and add a flag so customer analysis can exclude these orders.
ALTER TABLE dbo.order_clean ADD customer_flag VARCHAR(20);
GO
UPDATE dbo.order_clean
SET customer_flag = CASE
        WHEN customer_id IS NULL THEN 'No customer'
        WHEN NOT EXISTS (SELECT 1 FROM dbo.customers_cleaned c WHERE c.customer_id = order_clean.customer_id)
             THEN 'Customer not found'
        ELSE 'Valid'
    END;

/* ---------------------------------------------------------------------
   4. ORDER ITEMS
   Problems: quantity NULL or negative
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.order_item_cleaned','U') IS NOT NULL DROP TABLE dbo.order_item_cleaned;
SELECT * INTO dbo.order_item_cleaned FROM dbo.order_items;

-- Invalid quantity (NULL or <= 0) becomes NULL in quantity_clean, so it is excluded from revenue
ALTER TABLE dbo.order_item_cleaned ADD quantity_clean INT;
GO
UPDATE dbo.order_item_cleaned
SET quantity_clean = CASE WHEN quantity > 0 THEN quantity END;

/* ---------------------------------------------------------------------
   5. PAYMENTS
   Problems: payment_method in different spellings / cases
   (payment_status is already clean; amount mismatches are checked in profiling)
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.payments_clean','U') IS NOT NULL DROP TABLE dbo.payments_clean;
SELECT * INTO dbo.payments_clean FROM dbo.payments;

UPDATE dbo.payments_clean
SET payment_method = CASE
        WHEN LOWER(TRIM(payment_method)) = 'upi'                          THEN 'UPI'
        WHEN LOWER(TRIM(payment_method)) IN ('cod','cash on delivery')   THEN 'COD'
        WHEN LOWER(TRIM(payment_method)) = 'credit card'                  THEN 'Credit Card'
        WHEN LOWER(TRIM(payment_method)) = 'debit card'                   THEN 'Debit Card'
        WHEN LOWER(TRIM(payment_method)) = 'net banking'                  THEN 'Net Banking'
        ELSE TRIM(payment_method)
    END;

/* ---------------------------------------------------------------------
   6. RETURNS
   Problems: 'damaged' and 'Damaged product' are the same reason
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.return_clean','U') IS NOT NULL DROP TABLE dbo.return_clean;
SELECT * INTO dbo.return_clean FROM dbo.returns;

UPDATE dbo.return_clean
SET return_reason = CASE
        WHEN LOWER(TRIM(return_reason)) IN ('damaged','damaged product') THEN 'Damaged product'
        ELSE TRIM(return_reason)
    END;
GO

/* ---------------------------------------------------------------------
   CHECKS - run these after the script (results should match the comments)
   --------------------------------------------------------------------- */
SELECT customer_id, COUNT(*) AS c FROM dbo.customers_cleaned GROUP BY customer_id HAVING COUNT(*) > 1;  -- 0 rows
SELECT order_id,    COUNT(*) AS c FROM dbo.order_clean       GROUP BY order_id    HAVING COUNT(*) > 1;  -- 0 rows
SELECT DISTINCT city           FROM dbo.customers_cleaned ORDER BY city;                                 -- 10 cities + Unknown
SELECT DISTINCT order_status   FROM dbo.order_clean;                                                     -- 5 statuses
SELECT DISTINCT payment_method FROM dbo.payments_clean;                                                  -- 5 methods
SELECT DISTINCT category       FROM dbo.products_clean;                                                  -- 6 categories
SELECT MIN(signup_date) AS first_signup, MAX(signup_date) AS last_signup FROM dbo.customers_cleaned;     -- about 2024-07 to 2025-11
SELECT MIN(order_date)  AS first_order,  MAX(order_date)  AS last_order  FROM dbo.order_clean;           -- about 2025-01 to 2026-11
