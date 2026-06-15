-- =====================================================================
-- "Querying Data with SQL - DOMAIN TASK"
-- Real business questions an e-commerce team would ask.
-- Each query answers a concrete domain problem.
-- =====================================================================
USE ecommerce;

-- D1. MONTHLY REVENUE REPORT (only fulfilled orders count as revenue)
SELECT DATE_FORMAT(o.order_date, '%Y-%m') AS month,
       COUNT(DISTINCT o.id)               AS orders_count,
       SUM(o.total_amount)                AS revenue
FROM orders o
WHERE o.status IN ('PAID','SHIPPED','DELIVERED')
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY month;

-- D2. TOP 3 BEST-SELLING PRODUCTS BY UNITS SOLD
SELECT p.name, SUM(oi.quantity) AS units_sold
FROM order_items oi
JOIN products p ON p.id = oi.product_id
GROUP BY p.id, p.name
ORDER BY units_sold DESC
LIMIT 3;

-- D3. CUSTOMER LIFETIME VALUE (CLV) ranking
SELECT c.id,
       CONCAT(c.first_name,' ',c.last_name) AS customer,
       c.country,
       COUNT(DISTINCT o.id) AS total_orders,
       COALESCE(SUM(o.total_amount), 0) AS lifetime_value
FROM customers c
LEFT JOIN orders o ON o.customer_id = c.id
                  AND o.status <> 'CANCELLED'
GROUP BY c.id, customer, c.country
ORDER BY lifetime_value DESC;

-- D4. REVENUE BY COUNTRY
SELECT c.country,
       SUM(o.total_amount) AS revenue,
       COUNT(DISTINCT o.id) AS orders
FROM customers c
JOIN orders o ON o.customer_id = c.id
WHERE o.status <> 'CANCELLED'
GROUP BY c.country
ORDER BY revenue DESC;

-- D5. PRODUCTS LOW ON STOCK (inventory alert, threshold = 50)
SELECT name, stock_qty
FROM products
WHERE stock_qty < 50
ORDER BY stock_qty ASC;

-- D6. CART / ORDER COMPOSITION: items per order with line totals
SELECT o.id AS order_id,
       p.name AS product,
       oi.quantity,
       oi.unit_price,
       (oi.quantity * oi.unit_price) AS line_total
FROM orders o
JOIN order_items oi ON oi.order_id = o.id
JOIN products p ON p.id = oi.product_id
ORDER BY o.id, line_total DESC;

-- D7. REPEAT CUSTOMERS (more than one non-cancelled order)
SELECT c.id, CONCAT(c.first_name,' ',c.last_name) AS customer,
       COUNT(*) AS order_count
FROM customers c
JOIN orders o ON o.customer_id = c.id AND o.status <> 'CANCELLED'
GROUP BY c.id, customer
HAVING COUNT(*) > 1;

-- D8. AVERAGE ORDER VALUE (AOV)
SELECT ROUND(AVG(total_amount), 2) AS avg_order_value
FROM orders
WHERE status <> 'CANCELLED';

-- D9. CATEGORY PERFORMANCE: revenue rolled up to top-level category
SELECT COALESCE(parent.name, cat.name) AS top_category,
       SUM(oi.quantity * oi.unit_price) AS revenue
FROM order_items oi
JOIN products p   ON p.id = oi.product_id
JOIN categories cat ON cat.id = p.category_id
LEFT JOIN categories parent ON parent.id = cat.parent_id
GROUP BY top_category
ORDER BY revenue DESC;

-- D10. CANCELLATION RATE per month
SELECT DATE_FORMAT(order_date, '%Y-%m') AS month,
       SUM(status = 'CANCELLED') AS cancelled,
       COUNT(*)                  AS total,
       ROUND(100 * SUM(status = 'CANCELLED') / COUNT(*), 1) AS cancel_rate_pct
FROM orders
GROUP BY DATE_FORMAT(order_date, '%Y-%m')
ORDER BY month;

-- D11. PARTITION PRUNING DEMO: only the p2025 partition is scanned.
--      Run with EXPLAIN to show the optimizer prunes other partitions.
EXPLAIN
SELECT * FROM orders
WHERE order_date BETWEEN '2025-01-01' AND '2025-12-31';

-- D12. HIGHEST-RATED PRODUCT PER CATEGORY (window function)
SELECT category, product, avg_rating FROM (
    SELECT cat.name AS category,
           p.name   AS product,
           ROUND(AVG(r.rating),2) AS avg_rating,
           ROW_NUMBER() OVER (PARTITION BY cat.id ORDER BY AVG(r.rating) DESC) AS rn
    FROM reviews r
    JOIN products p ON p.id = r.product_id
    JOIN categories cat ON cat.id = p.category_id
    GROUP BY cat.id, cat.name, p.id, p.name
) ranked
WHERE rn = 1;
