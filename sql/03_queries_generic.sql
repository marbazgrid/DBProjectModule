-- =====================================================================
-- "Querying Data with SQL - GENERIC TASK"
-- Demonstrates core SQL: SELECT, WHERE, JOIN, GROUP BY, HAVING,
-- ORDER BY, subqueries, aggregates, set operations, window functions.
-- Run each query independently.
-- =====================================================================
USE ecommerce;

-- 1. Simple projection + filter
SELECT id, name, price
FROM products
WHERE price > 50
ORDER BY price DESC;

-- 2. INNER JOIN: each order with its customer
SELECT o.id AS order_id, o.order_date, c.first_name, c.last_name, o.total_amount
FROM orders o
INNER JOIN customers c ON c.id = o.customer_id
ORDER BY o.order_date;

-- 3. LEFT JOIN: all products, even those never ordered
SELECT p.name, COALESCE(SUM(oi.quantity), 0) AS total_sold
FROM products p
LEFT JOIN order_items oi ON oi.product_id = p.id
GROUP BY p.id, p.name
ORDER BY total_sold DESC;

-- 4. Aggregate + GROUP BY + HAVING: customers who spent more than 100
SELECT c.first_name, c.last_name, SUM(o.total_amount) AS lifetime_value
FROM customers c
JOIN orders o ON o.customer_id = c.id
GROUP BY c.id, c.first_name, c.last_name
HAVING SUM(o.total_amount) > 100
ORDER BY lifetime_value DESC;

-- 5. Subquery in WHERE: products priced above the average price
SELECT name, price
FROM products
WHERE price > (SELECT AVG(price) FROM products);

-- 6. Correlated subquery: products with at least one 5-star review
SELECT p.name
FROM products p
WHERE EXISTS (
    SELECT 1 FROM reviews r
    WHERE r.product_id = p.id AND r.rating = 5
);

-- 7. Aggregate per group: average rating per product
SELECT p.name, ROUND(AVG(r.rating), 2) AS avg_rating, COUNT(r.id) AS num_reviews
FROM products p
JOIN reviews r ON r.product_id = p.id
GROUP BY p.id, p.name
ORDER BY avg_rating DESC;

-- 8. DISTINCT + multi-table: countries that have placed orders
SELECT DISTINCT c.country
FROM customers c
JOIN orders o ON o.customer_id = c.id;

-- 9. Window function: rank products by revenue
SELECT p.name,
       SUM(oi.quantity * oi.unit_price) AS revenue,
       RANK() OVER (ORDER BY SUM(oi.quantity * oi.unit_price) DESC) AS revenue_rank
FROM products p
JOIN order_items oi ON oi.product_id = p.id
GROUP BY p.id, p.name;

-- 10. CASE expression: bucket orders by size
SELECT id,
       total_amount,
       CASE
           WHEN total_amount >= 1000 THEN 'LARGE'
           WHEN total_amount >= 100  THEN 'MEDIUM'
           ELSE 'SMALL'
       END AS order_size
FROM orders;

-- 11. Self-join on category hierarchy: child -> parent name
SELECT child.name AS category, parent.name AS parent_category
FROM categories child
LEFT JOIN categories parent ON parent.id = child.parent_id;

-- 12. UNION: a combined contact list (just demonstrates set operation)
SELECT first_name AS name, 'CUSTOMER' AS type FROM customers
UNION
SELECT name, 'PRODUCT' AS type FROM products
ORDER BY type, name;
