/* =====================================================================
   E-COMMERCE SQL PROJECT - 04 WINDOW FUNCTIONS
   Run 02_cleaning.sql and 03_kpis.sql first (this file uses vw_sales_lines).
   ===================================================================== */
USE EcomProject;
GO

/* ---------------------------------------------------------------------
   Q1. Top 3 products by revenue in each category
   Idea: total revenue per product -> rank inside each category -> keep rank <= 3
   --------------------------------------------------------------------- */
WITH product_rev AS (
    SELECT category, product_name, SUM(revenue) AS revenue
    FROM dbo.vw_sales_lines
    GROUP BY category, product_name
),
ranked AS (
    SELECT category, product_name, revenue,
           DENSE_RANK() OVER (PARTITION BY category ORDER BY revenue DESC) AS rnk
    FROM product_rev
)
SELECT category, product_name, revenue, rnk
FROM ranked
WHERE rnk <= 3
ORDER BY category, rnk;

/* ---------------------------------------------------------------------
   Q2. Monthly revenue with a running (cumulative) total
   --------------------------------------------------------------------- */
WITH monthly AS (
    SELECT YEAR(order_date) AS yr, MONTH(order_date) AS mth, SUM(revenue) AS revenue
    FROM dbo.vw_sales_lines
    WHERE order_date IS NOT NULL
    GROUP BY YEAR(order_date), MONTH(order_date)
)
SELECT yr, mth, revenue,
       SUM(revenue) OVER (ORDER BY yr, mth
                          ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_total
FROM monthly
ORDER BY yr, mth;

/* ---------------------------------------------------------------------
   Q3. Month-on-month (MoM) revenue growth %
   LAG() brings the previous month's revenue into the current row.
   The first month has no previous month, so its growth is NULL (correct).
   --------------------------------------------------------------------- */
WITH monthly AS (
    SELECT YEAR(order_date) AS yr, MONTH(order_date) AS mth, SUM(revenue) AS revenue
    FROM dbo.vw_sales_lines
    WHERE order_date IS NOT NULL
    GROUP BY YEAR(order_date), MONTH(order_date)
),
with_prev AS (
    SELECT yr, mth, revenue,
           LAG(revenue) OVER (ORDER BY yr, mth) AS prev_revenue
    FROM monthly
)
SELECT yr, mth, revenue, prev_revenue,
       CAST((revenue - prev_revenue) * 100.0 / NULLIF(prev_revenue, 0) AS DECIMAL(6,2)) AS mom_growth_pct
FROM with_prev
ORDER BY yr, mth;

/* ---------------------------------------------------------------------
   Q4. Rank cities by revenue + each city's share of total revenue
   --------------------------------------------------------------------- */
WITH city_rev AS (
    SELECT city, SUM(revenue) AS revenue
    FROM dbo.vw_sales_lines
    GROUP BY city
)
SELECT city, revenue,
       ROW_NUMBER() OVER (ORDER BY revenue DESC) AS row_num,
       RANK()       OVER (ORDER BY revenue DESC) AS rnk,
       DENSE_RANK() OVER (ORDER BY revenue DESC) AS dense_rnk,
       CAST(revenue * 100.0 / SUM(revenue) OVER () AS DECIMAL(5,2)) AS share_pct
FROM city_rev
ORDER BY revenue DESC;

/* ---------------------------------------------------------------------
   Q5. Tie demo: ROW_NUMBER vs RANK vs DENSE_RANK (interview favourite)
   B and C have the same score, so see how each function treats the tie.
   Expected: row_number 1,2,3,4 | rank 1,2,2,4 | dense_rank 1,2,2,3
   --------------------------------------------------------------------- */
SELECT v.name, v.score,
       ROW_NUMBER() OVER (ORDER BY v.score DESC) AS row_num,
       RANK()       OVER (ORDER BY v.score DESC) AS rnk,
       DENSE_RANK() OVER (ORDER BY v.score DESC) AS dense_rnk
FROM (VALUES ('A',100),('B',90),('C',90),('D',80)) AS v(name, score);
