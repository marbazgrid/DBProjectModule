-- =====================================================================
-- E-Commerce Order Management System - SCHEMA (DDL)
-- Covers: Relational Model Design, RDBMS concepts, Indexing, Partitioning
-- Target RDBMS: MySQL 8.x
-- =====================================================================

DROP DATABASE IF EXISTS ecommerce;
CREATE DATABASE ecommerce CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE ecommerce;

-- ---------------------------------------------------------------------
-- CATEGORIES  (self-referencing hierarchy: a category can have a parent)
-- ---------------------------------------------------------------------
CREATE TABLE categories (
    id            BIGINT AUTO_INCREMENT PRIMARY KEY,
    name          VARCHAR(100) NOT NULL,
    parent_id     BIGINT NULL,
    created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_category_name UNIQUE (name),
    CONSTRAINT fk_category_parent FOREIGN KEY (parent_id)
        REFERENCES categories(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- CUSTOMERS
-- ---------------------------------------------------------------------
CREATE TABLE customers (
    id            BIGINT AUTO_INCREMENT PRIMARY KEY,
    first_name    VARCHAR(50)  NOT NULL,
    last_name     VARCHAR(50)  NOT NULL,
    email         VARCHAR(150) NOT NULL,
    phone         VARCHAR(20),
    country       VARCHAR(50)  NOT NULL DEFAULT 'Unknown',
    created_at    TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_customer_email UNIQUE (email)
) ENGINE=InnoDB;

-- Index to speed up filtering customers by country (Indexing demo)
CREATE INDEX idx_customers_country ON customers(country);

-- ---------------------------------------------------------------------
-- PRODUCTS
-- ---------------------------------------------------------------------
CREATE TABLE products (
    id            BIGINT AUTO_INCREMENT PRIMARY KEY,
    name          VARCHAR(150)  NOT NULL,
    description   TEXT,
    price         DECIMAL(10,2) NOT NULL CHECK (price >= 0),
    stock_qty     INT           NOT NULL DEFAULT 0 CHECK (stock_qty >= 0),
    category_id   BIGINT,
    created_at    TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_product_category FOREIGN KEY (category_id)
        REFERENCES categories(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- Composite index: queries that filter by category and order by price
CREATE INDEX idx_products_category_price ON products(category_id, price);

-- ---------------------------------------------------------------------
-- ORDERS  (PARTITIONED BY YEAR on order_date -> Database Partitioning)
-- NOTE: In MySQL, every column in a PK/UNIQUE must be in the partition key,
--       so the PK is composite (id, order_date).
-- ---------------------------------------------------------------------
CREATE TABLE orders (
    id            BIGINT AUTO_INCREMENT NOT NULL,
    customer_id   BIGINT NOT NULL,
    order_date    DATE   NOT NULL,
    status        ENUM('PENDING','PAID','SHIPPED','DELIVERED','CANCELLED')
                       NOT NULL DEFAULT 'PENDING',
    total_amount  DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    PRIMARY KEY (id, order_date),
    KEY fk_order_customer (customer_id),
    CONSTRAINT fk_order_customer FOREIGN KEY (customer_id)
        REFERENCES customers(id)
) ENGINE=InnoDB
PARTITION BY RANGE (YEAR(order_date)) (
    PARTITION p2023 VALUES LESS THAN (2024),
    PARTITION p2024 VALUES LESS THAN (2025),
    PARTITION p2025 VALUES LESS THAN (2026),
    PARTITION pmax  VALUES LESS THAN MAXVALUE
);

-- Index to support status-based reporting
CREATE INDEX idx_orders_status ON orders(status);

-- ---------------------------------------------------------------------
-- ORDER_ITEMS  (junction / line items, many-to-many between orders & products)
-- ---------------------------------------------------------------------
CREATE TABLE order_items (
    id            BIGINT AUTO_INCREMENT PRIMARY KEY,
    order_id      BIGINT NOT NULL,
    product_id    BIGINT NOT NULL,
    quantity      INT    NOT NULL CHECK (quantity > 0),
    unit_price    DECIMAL(10,2) NOT NULL,
    CONSTRAINT fk_item_product FOREIGN KEY (product_id)
        REFERENCES products(id)
) ENGINE=InnoDB;

CREATE INDEX idx_order_items_order   ON order_items(order_id);
CREATE INDEX idx_order_items_product ON order_items(product_id);

-- ---------------------------------------------------------------------
-- PAYMENTS  (one-to-one-ish with orders)
-- ---------------------------------------------------------------------
CREATE TABLE payments (
    id            BIGINT AUTO_INCREMENT PRIMARY KEY,
    order_id      BIGINT NOT NULL,
    method        ENUM('CARD','PAYPAL','BANK_TRANSFER','COD') NOT NULL,
    amount        DECIMAL(12,2) NOT NULL,
    paid_at       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE INDEX idx_payments_order ON payments(order_id);

-- ---------------------------------------------------------------------
-- REVIEWS  (customers review products)
-- ---------------------------------------------------------------------
CREATE TABLE reviews (
    id            BIGINT AUTO_INCREMENT PRIMARY KEY,
    product_id    BIGINT NOT NULL,
    customer_id   BIGINT NOT NULL,
    rating        TINYINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment       VARCHAR(500),
    created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_review_product  FOREIGN KEY (product_id)  REFERENCES products(id),
    CONSTRAINT fk_review_customer FOREIGN KEY (customer_id) REFERENCES customers(id),
    CONSTRAINT uq_review_per_customer_product UNIQUE (product_id, customer_id)
) ENGINE=InnoDB;

-- =====================================================================
-- A read-optimized VIEW (RDBMS concept demo)
-- =====================================================================
CREATE OR REPLACE VIEW v_order_summary AS
SELECT  o.id            AS order_id,
        o.order_date,
        o.status,
        c.id            AS customer_id,
        CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
        c.country,
        o.total_amount
FROM    orders o
JOIN    customers c ON c.id = o.customer_id;
