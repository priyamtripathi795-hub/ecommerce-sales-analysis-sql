USE EcomProject;
GO

/* Sales definition:
   - Delivered and Shipped orders only
   - Invalid quantities are excluded
   - Rows without a unit price are excluded because revenue cannot be
     calculated reliably for those items
   - Revenue = valid quantity * item unit price
*/
CREATE OR ALTER VIEW dbo.sales_valid AS
SELECT
    oi.order_item_id,
    oi.order_id,
    oi.product_id,
    oi.quantity_clean,
    oi.unit_price,
    CAST(oi.quantity_clean * oi.unit_price AS DECIMAL(18,2)) AS revenue,
    oc.customer_id,
    oc.order_date
FROM dbo.order_item_cleaned AS oi
INNER JOIN dbo.order_clean AS oc
    ON oi.order_id = oc.order_id
WHERE oc.order_status IN ('Delivered', 'Shipped')
  AND oi.quantity_clean > 0
  AND oi.unit_price IS NOT NULL;
GO

/* Overall revenue, distinct orders, and average order value.
   Orders in this view have at least one valid, priced sales line. */
SELECT
    SUM(revenue) AS total_revenue,
    COUNT(DISTINCT order_id) AS total_orders,
    CAST(
        SUM(revenue) / NULLIF(COUNT(DISTINCT order_id), 0)
        AS DECIMAL(18,2)
    ) AS average_order_value
FROM dbo.sales_valid;
GO

/* Top 10 products by revenue */
SELECT TOP (10)
    p.product_name,
    p.category,
    SUM(s.revenue) AS revenue,
    SUM(s.quantity_clean) AS units_sold
FROM dbo.sales_valid AS s
INNER JOIN dbo.products_clean AS p
    ON s.product_id = p.product_id
GROUP BY p.product_name, p.category
ORDER BY revenue DESC;
GO

/* Revenue share by category */
SELECT
    p.category,
    SUM(s.revenue) AS revenue,
    CAST(
        100.0 * SUM(s.revenue)
        / NULLIF(SUM(SUM(s.revenue)) OVER (), 0)
        AS DECIMAL(6,2)
    ) AS revenue_share_pct
FROM dbo.sales_valid AS s
INNER JOIN dbo.products_clean AS p
    ON s.product_id = p.product_id
GROUP BY p.category
ORDER BY revenue DESC;
GO

/* Revenue share by customer city.
   Orders with missing or unmatched customers are excluded from this
   customer-level view, but remain included in overall sales revenue. */
SELECT
    c.city,
    SUM(s.revenue) AS revenue,
    CAST(
        100.0 * SUM(s.revenue)
        / NULLIF(SUM(SUM(s.revenue)) OVER (), 0)
        AS DECIMAL(6,2)
    ) AS revenue_share_pct
FROM dbo.sales_valid AS s
INNER JOIN dbo.customers_cleaned AS c
    ON s.customer_id = c.customer_id
GROUP BY c.city
ORDER BY revenue DESC;
GO

/* Monthly revenue. Rows with an unknown order date cannot be assigned
   to a month and are excluded from this time-series result. */
SELECT
    YEAR(order_date) AS order_year,
    MONTH(order_date) AS order_month,
    SUM(revenue) AS revenue
FROM dbo.sales_valid
WHERE order_date IS NOT NULL
GROUP BY YEAR(order_date), MONTH(order_date)
ORDER BY order_year, order_month;
GO

/* Successful payments by payment method.
   Payment amount is reported separately from item-based sales revenue. */
SELECT
    payment_method,
    COUNT(*) AS successful_payment_count,
    SUM(amount) AS successful_payment_amount,
    CAST(
        100.0 * COUNT(*)
        / NULLIF(SUM(COUNT(*)) OVER (), 0)
        AS DECIMAL(6,2)
    ) AS payment_count_share_pct
FROM dbo.payments_clean
WHERE payment_status = 'Success'
GROUP BY payment_method
ORDER BY successful_payment_count DESC;
GO

/* Return rate based on order status, using the documented denominator:
   Returned / (Delivered + Shipped + Returned). */
WITH eligible_orders AS (
    SELECT order_id, order_status
    FROM dbo.order_clean
    WHERE order_status IN ('Delivered', 'Shipped', 'Returned')
)
SELECT
    COUNT(DISTINCT CASE WHEN order_status = 'Returned' THEN order_id END)
        AS returned_orders,
    COUNT(DISTINCT order_id) AS eligible_orders,
    CAST(
        100.0 * COUNT(DISTINCT CASE WHEN order_status = 'Returned' THEN order_id END)
        / NULLIF(COUNT(DISTINCT order_id), 0)
        AS DECIMAL(6,2)
    ) AS return_rate_pct
FROM eligible_orders;
GO
