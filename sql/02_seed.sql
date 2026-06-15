-- =====================================================================
-- E-Commerce Order Management System - SEED DATA
-- =====================================================================
USE ecommerce;

-- Categories (with hierarchy)
INSERT INTO categories (id, name, parent_id) VALUES
    (1, 'Electronics', NULL),
    (2, 'Computers',   1),
    (3, 'Phones',      1),
    (4, 'Books',       NULL),
    (5, 'Fiction',     4),
    (6, 'Home',        NULL);

-- Customers
INSERT INTO customers (id, first_name, last_name, email, phone, country) VALUES
    (1, 'Alice',   'Johnson', 'alice@example.com',   '111-1111', 'USA'),
    (2, 'Bob',     'Smith',   'bob@example.com',     '222-2222', 'USA'),
    (3, 'Carlos',  'Garcia',  'carlos@example.com',  '333-3333', 'Spain'),
    (4, 'Diana',   'Patel',   'diana@example.com',   '444-4444', 'India'),
    (5, 'Erik',    'Olsen',   'erik@example.com',    '555-5555', 'Norway'),
    (6, 'Fatima',  'Khan',    'fatima@example.com',  '666-6666', 'India');

-- Products
INSERT INTO products (id, name, description, price, stock_qty, category_id) VALUES
    (1, 'Laptop Pro 15',  '15-inch performance laptop', 1299.00, 25, 2),
    (2, 'Wireless Mouse', 'Ergonomic wireless mouse',     24.99, 200, 2),
    (3, 'Smartphone X',   'Flagship smartphone',         899.00, 40, 3),
    (4, 'USB-C Cable',    'Durable 2m cable',              9.99, 500, 1),
    (5, 'The Great Novel','Bestselling fiction',          14.50, 80, 5),
    (6, 'Coffee Maker',   'Drip coffee machine',          49.95, 60, 6),
    (7, 'Mechanical KB',  'RGB mechanical keyboard',      79.00, 35, 2);

-- Orders (spanning multiple years to exercise partitioning)
INSERT INTO orders (id, customer_id, order_date, status, total_amount) VALUES
    (1, 1, '2023-05-10', 'DELIVERED', 1323.99),
    (2, 2, '2024-01-15', 'DELIVERED',  899.00),
    (3, 3, '2024-06-20', 'SHIPPED',     74.97),
    (4, 1, '2025-02-01', 'PAID',        93.50),
    (5, 4, '2025-03-12', 'PENDING',     49.95),
    (6, 5, '2025-03-15', 'CANCELLED',   24.99),
    (7, 6, '2025-04-01', 'DELIVERED',   93.99);

-- Order items
INSERT INTO order_items (order_id, product_id, quantity, unit_price) VALUES
    (1, 1, 1, 1299.00),
    (1, 2, 1,   24.99),
    (2, 3, 1,  899.00),
    (3, 4, 3,    9.99),
    (3, 2, 1,   24.99),
    (3, 5, 1,   14.50),
    (4, 7, 1,   79.00),
    (4, 5, 1,   14.50),
    (5, 6, 1,   49.95),
    (6, 2, 1,   24.99),
    (7, 6, 1,   49.95),
    (7, 7, 1,   79.00) ;

-- Payments
INSERT INTO payments (order_id, method, amount) VALUES
    (1, 'CARD',          1323.99),
    (2, 'PAYPAL',         899.00),
    (3, 'CARD',            74.97),
    (4, 'BANK_TRANSFER',   93.50),
    (7, 'COD',             93.99);

-- Reviews
INSERT INTO reviews (product_id, customer_id, rating, comment) VALUES
    (1, 1, 5, 'Excellent laptop, very fast.'),
    (3, 2, 4, 'Great phone but battery could be better.'),
    (2, 3, 5, 'Best mouse I have owned.'),
    (5, 1, 3, 'Decent read.'),
    (6, 4, 4, 'Makes good coffee.'),
    (7, 6, 5, 'Love the RGB.');
