USE EcomProject;
GO

/* 1. Top 3 products by revenue within each category.
   Uses the same valid-sales definition as 03_kpis.sql. */
WITH product_revenue AS (
    SELECT
        p.category,
        p.product_name,
        SUM(s.revenue) AS revenue
    FROM dbo.sales_valid AS s
    INNER JOIN dbo.products_clean AS p
        ON s.product_id = p.product_id
    GROUP BY p.category, p.product_name
),
ranked_products AS (
    SELECT
        category,
        product_name,
        revenue,
        DENSE_RANK() OVER (
            PARTITION BY category
            ORDER BY revenue DESC
        ) AS revenue_rank
    FROM product_revenue
)
SELECT
    category,
    product_name,
    revenue,
    revenue_rank
FROM ranked_products
WHERE revenue_rank <= 3
ORDER BY category, revenue_rank, product_name;
GO

/* 2. Monthly revenue and running total.
   Orders with missing dates cannot be included in a monthly trend. */
WITH monthly_revenue AS (
    SELECT
        YEAR(order_date) AS order_year,
        MONTH(order_date) AS order_month,
        SUM(revenue) AS revenue
    FROM dbo.sales_valid
    WHERE order_date IS NOT NULL
    GROUP BY YEAR(order_date), MONTH(order_date)
)
SELECT
    order_year,
    order_month,
    revenue,
    SUM(revenue) OVER (
        ORDER BY order_year, order_month
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_revenue
FROM monthly_revenue
ORDER BY order_year, order_month;
GO

/* 3. Month-over-month revenue change */
WITH monthly_revenue AS (
    SELECT
        YEAR(order_date) AS order_year,
        MONTH(order_date) AS order_month,
        SUM(revenue) AS revenue
    FROM dbo.sales_valid
    WHERE order_date IS NOT NULL
    GROUP BY YEAR(order_date), MONTH(order_date)
),
revenue_with_previous_month AS (
    SELECT
        order_year,
        order_month,
        revenue,
        LAG(revenue) OVER (
            ORDER BY order_year, order_month
        ) AS previous_month_revenue
    FROM monthly_revenue
)
SELECT
    order_year,
    order_month,
    revenue,
    previous_month_revenue,
    CAST(
        100.0 * (revenue - previous_month_revenue)
        / NULLIF(previous_month_revenue, 0)
        AS DECIMAL(8,2)
    ) AS mom_growth_pct
FROM revenue_with_previous_month
ORDER BY order_year, order_month;
GO
