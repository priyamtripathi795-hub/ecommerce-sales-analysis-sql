
  GO
-- only Delivered and Shipped orders count as sales
CREATE OR ALTER VIEW sales_valid AS
SELECT oi.*, oc.customer_id, oc.order_date_new
FROM order_item_cleaned oi
JOIN order_clean oc ON oi.order_id = oc.order_id
WHERE oc.order_status IN ('Delivered', 'Shipped');
GO

-- total revenue, orders, average order value
SELECT SUM(revenue) AS total_revenue,
       COUNT(DISTINCT order_id) AS total_orders,
       SUM(revenue) / COUNT(DISTINCT order_id) AS avg_order_value
FROM sales_valid;

-- top 10 products
SELECT TOP 10 p.product_name, p.category,
       SUM(s.revenue) AS revenue, SUM(s.quantity_clean) AS units_sold
FROM sales_valid s
JOIN products_clean p ON s.product_id = p.product_id
GROUP BY p.product_name, p.category
ORDER BY revenue DESC;

-- revenue share by category
SELECT p.category, SUM(s.revenue) AS revenue,
       CAST(100 * SUM(s.revenue) / SUM(SUM(s.revenue)) OVER() AS DECIMAL(5,2)) AS share_pct
FROM sales_valid s
JOIN products_clean p ON s.product_id = p.product_id
GROUP BY p.category
ORDER BY revenue DESC;

-- revenue share by city
SELECT c.city, SUM(s.revenue) AS revenue,
       CAST(100 * SUM(s.revenue) / SUM(SUM(s.revenue)) OVER() AS DECIMAL(5,2)) AS share_pct
FROM sales_valid s
JOIN customers_cleaned c ON s.customer_id = c.customer_id
GROUP BY c.city
ORDER BY revenue DESC;

-- monthly revenue
SELECT YEAR(order_date_new) AS yr, MONTH(order_date_new) AS mnth,
       SUM(revenue) AS revenue
FROM sales_valid
GROUP BY YEAR(order_date_new), MONTH(order_date_new)
ORDER BY yr, mnth;

select payment_method ,count(*),sum(amount) as amount,
cast(100*count(*)/sum(count(*)) over() as decimal(5,2)) as share_pct
from payment_clean
where payment_status='Success'
group by payment_method
