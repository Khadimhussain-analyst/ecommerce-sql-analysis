-- Analysis

-- Q1. Overall KPIs: revenue, orders, average order value
SELECT  COUNT(*)                         AS total_orders,
        ROUND(SUM(order_total), 2)       AS total_revenue,
        ROUND(AVG(order_total), 2)       AS avg_order_value
FROM    v_order_totals
WHERE   status IN ('delivered','shipped');

-- Q2. Monthly revenue with month-over-month growth (CTE + LAG)
WITH monthly AS (
    SELECT  DATE_FORMAT(order_date, '%Y-%m-01') AS month,
            SUM(order_total)                    AS revenue
    FROM    v_order_totals
    WHERE   status IN ('delivered','shipped')
    GROUP BY DATE_FORMAT(order_date, '%Y-%m-01')
)
SELECT  month,
        ROUND(revenue, 2) AS revenue,
        ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month))
              / NULLIF(LAG(revenue) OVER (ORDER BY month), 0), 1) AS mom_growth_pct
FROM    monthly
ORDER BY month;
-- Q3. Running (cumulative) revenue by month (window function)
WITH monthly AS (
    SELECT  DATE_FORMAT(order_date, '%Y-%m-01') AS month,
            SUM(order_total)                    AS revenue
    FROM    v_order_totals
    WHERE   status IN ('delivered','shipped')
    GROUP BY DATE_FORMAT(order_date, '%Y-%m-01')
)
SELECT  month,
        ROUND(revenue, 2) AS revenue,
        ROUND(SUM(revenue) OVER (ORDER BY month), 2) AS cumulative_revenue
FROM    monthly
ORDER BY month;

-- Q4. Revenue and share by category (JOIN + window for % share)
SELECT  c.category_name,
        ROUND(SUM(oi.quantity * oi.unit_price), 2) AS revenue,
        ROUND(100.0 * SUM(oi.quantity * oi.unit_price)
              / SUM(SUM(oi.quantity * oi.unit_price)) OVER (), 1) AS pct_of_total
FROM    order_items oi
JOIN    orders     o ON o.order_id    = oi.order_id
JOIN    products   p ON p.product_id  = oi.product_id
JOIN    categories c ON c.category_id = p.category_id
WHERE   o.status IN ('delivered','shipped')
GROUP BY c.category_name
ORDER BY revenue DESC;

-- Q5. Best-selling product in each category (ROW_NUMBER)
WITH product_sales AS (
    SELECT  c.category_name, p.product_name,
            SUM(oi.quantity) AS units_sold,
            ROW_NUMBER() OVER (PARTITION BY c.category_name
                               ORDER BY SUM(oi.quantity) DESC) AS rn
    FROM    order_items oi
    JOIN    orders o     ON o.order_id    = oi.order_id
    JOIN    products p   ON p.product_id  = oi.product_id
    JOIN    categories c ON c.category_id = p.category_id
    WHERE   o.status IN ('delivered','shipped')
    GROUP BY c.category_name, p.product_name
)
SELECT category_name, product_name, units_sold
FROM   product_sales
WHERE  rn = 1
ORDER BY units_sold DESC;

-- Q6. Top 10 customers by lifetime value (RANK)
SELECT  RANK() OVER (ORDER BY SUM(v.order_total) DESC) AS rnk,
        cu.full_name, cu.city,
        COUNT(*)                     AS orders,
        ROUND(SUM(v.order_total), 2) AS lifetime_value
FROM    v_order_totals v
JOIN    customers cu ON cu.customer_id = v.customer_id
WHERE   v.status IN ('delivered','shipped')
GROUP BY cu.customer_id, cu.full_name, cu.city
ORDER BY rnk
LIMIT 10;

-- Q7. Repeat vs one-time customers (CTE + CASE)
WITH cust_orders AS (
    SELECT customer_id, COUNT(*) AS n_orders
    FROM   orders
    WHERE  status IN ('delivered','shipped')
    GROUP BY customer_id
)
SELECT  CASE WHEN n_orders = 1 THEN 'One-time' ELSE 'Repeat' END AS customer_type,
        COUNT(*) AS customers,
        ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM    cust_orders
GROUP BY 1;



-- Q8. Order status breakdown (cancellation / return rate)
SELECT  status,
        COUNT(*) AS orders,
        ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM    orders
GROUP BY status
ORDER BY orders DESC;

-- Q9. Products that were never sold (LEFT JOIN anti-join)
SELECT  p.product_id, p.product_name, p.unit_price
FROM    products p
LEFT JOIN order_items oi ON oi.product_id = p.product_id
WHERE   oi.order_item_id IS NULL;

-- Q10. Revenue by city
SELECT  cu.city,
        COUNT(DISTINCT cu.customer_id)  AS customers,
        ROUND(SUM(v.order_total), 2)    AS revenue
FROM    v_order_totals v
JOIN    customers cu ON cu.customer_id = v.customer_id
WHERE   v.status IN ('delivered','shipped')
GROUP BY cu.city
ORDER BY revenue DESC;

-- Q11. Payment method preference
SELECT  method,
        COUNT(*) AS payments,
        ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM    payments
GROUP BY method
ORDER BY payments DESC;

-- Q12. Customers who bought from 3+ different categories (HAVING)
SELECT  cu.full_name, COUNT(DISTINCT p.category_id) AS categories_bought
FROM    customers cu
JOIN    orders o       ON o.customer_id = cu.customer_id
JOIN    order_items oi ON oi.order_id   = o.order_id
JOIN    products p     ON p.product_id  = oi.product_id
WHERE   o.status IN ('delivered','shipped')
GROUP BY cu.customer_id, cu.full_name
HAVING  COUNT(DISTINCT p.category_id) >= 3
ORDER BY categories_bought DESC, cu.full_name;

-- Q13. Average days between a customer's consecutive orders (LAG)
WITH gaps AS (
    SELECT  customer_id,
            DATEDIFF(order_date,
                     LAG(order_date) OVER (PARTITION BY customer_id ORDER BY order_date)) AS days_gap
    FROM    orders
    WHERE   status IN ('delivered','shipped')
)
SELECT ROUND(AVG(days_gap), 1) AS avg_days_between_orders
FROM   gaps
WHERE  days_gap IS NOT NULL;

SELECT * FROM customers;
SELECT * FROM categories;
SELECT * FROM products;
SELECT * FROM orders;
SELECT * FROM order_items;
SELECT * FROM payments;
