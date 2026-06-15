# Technical Deep Dive: Key Components Explained

## 1. Database Schema & Normalization

### The 7 Tables

#### **CATEGORIES (Product Hierarchy)**
```sql
CREATE TABLE categories (
  id INT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(100) NOT NULL UNIQUE,
  parent_id INT,  -- Self-reference: category can have parent
  FOREIGN KEY (parent_id) REFERENCES categories(id)
);
```

**Why:** Allows organizing products into a tree structure.
- Electronics → Mobile Phones → Smartphones
- Electronics → Mobile Phones → Tablets

**Normalization:** ✅ Atomic (only name), ✅ No partial dependency, ✅ No transitive dependency

---

#### **CUSTOMERS (Buyers)**
```sql
CREATE TABLE customers (
  id INT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(100) NOT NULL,
  email VARCHAR(100) UNIQUE NOT NULL,
  country VARCHAR(50) NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_country (country),     -- Optimize "filter by country"
  INDEX idx_email (email)           -- Optimize "find by email"
);
```

**Why:** Separate from orders to avoid repeating customer data.
- ❌ If customer data in orders table: 100 orders from John = 100 duplicate rows
- ✅ One customer row, 100 order rows with customer_id FK

**Cardinality:** 1 customer : N orders

---

#### **PRODUCTS (Inventory)**
```sql
CREATE TABLE products (
  id INT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(200) NOT NULL,
  description TEXT,
  price DECIMAL(10,2) NOT NULL CHECK (price > 0),
  stock INT NOT NULL DEFAULT 0 CHECK (stock >= 0),
  category_id INT NOT NULL,
  FOREIGN KEY (category_id) REFERENCES categories(id),
  INDEX idx_category (category_id)
);
```

**Why:** Separate because:
- Many products in one category (1:N)
- Product appears in many orders (M:N via order_items)
- Stock management independent of orders

**Keys:**
- PK: id (product's unique identifier)
- FK: category_id (links to parent category)
- Index on category_id (for "products in category X" queries)

---

#### **ORDERS (Order Headers)**
```sql
CREATE TABLE orders (
  id INT PRIMARY KEY AUTO_INCREMENT,
  customer_id INT NOT NULL,
  total_amount DECIMAL(12,2) NOT NULL,
  status ENUM('PENDING', 'PROCESSING', 'COMPLETED', 'CANCELLED') DEFAULT 'PENDING',
  order_date DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (customer_id) REFERENCES customers(id),
  INDEX idx_customer (customer_id),
  INDEX idx_date (order_date),
  PARTITION BY RANGE (YEAR(order_date)) (...)  -- Partitioning!
);
```

**Why:**
- One row per checkout event (atomicity)
- Customer FK enforces referential integrity
- total_amount is denormalized (could be calculated from order_items) for query speed
- Partitioned by year for fast date-range queries

**Partitioning Example:**
```
Query: SELECT * FROM orders WHERE YEAR(order_date) = 2024
Result: MySQL scans ONLY 2024 partition, ignoring 2020-2023
Benefit: 10x faster for large tables
```

---

#### **ORDER_ITEMS (Line Items - Many-to-Many Resolution)**
```sql
CREATE TABLE order_items (
  order_id INT NOT NULL,
  product_id INT NOT NULL,
  quantity INT NOT NULL CHECK (quantity > 0),
  unit_price DECIMAL(10,2) NOT NULL,  -- SNAPSHOT at time of purchase
  PRIMARY KEY (order_id, product_id),  -- Composite PK
  FOREIGN KEY (order_id) REFERENCES orders(id),
  FOREIGN KEY (product_id) REFERENCES products(id),
  INDEX idx_product (product_id)
);
```

**Why This Table:**
- Products ↔ Orders is many-to-many (1 order has many items, 1 product in many orders)
- Resolved via junction table + composite PK

**unit_price = Snapshot:**
- ❌ WRONG: Store only product_id, read price from products table
  → If product price changes, historical orders show wrong price!
- ✅ RIGHT: Store unit_price at time of purchase
  → Historical accuracy, 2NF (no partial dependency)

**Composite PK:**
- (order_id, product_id) pair is unique
- Can't have duplicate items in same order
- Enforced by database constraint

---

#### **PAYMENTS (Payment Records)**
```sql
CREATE TABLE payments (
  id INT PRIMARY KEY AUTO_INCREMENT,
  order_id INT NOT NULL,
  amount DECIMAL(12,2) NOT NULL,
  status ENUM('PENDING', 'COMPLETED', 'REFUNDED') DEFAULT 'PENDING',
  payment_date DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (order_id) REFERENCES orders(id),
  INDEX idx_order (order_id)
);
```

**Why separate from orders:**
- Supports retries/partial payments (1 order could have multiple payment records)
- Decouples order lifecycle from payment lifecycle
- Audit trail (when was payment made? refunded?)

---

#### **REVIEWS (Customer Product Ratings)**
```sql
CREATE TABLE reviews (
  id INT PRIMARY KEY AUTO_INCREMENT,
  product_id INT NOT NULL,
  customer_id INT NOT NULL,
  rating INT NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment TEXT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY unique_review (product_id, customer_id),  -- One review per customer per product
  FOREIGN KEY (product_id) REFERENCES products(id),
  FOREIGN KEY (customer_id) REFERENCES customers(id),
  INDEX idx_product (product_id),
  INDEX idx_customer (customer_id)
);
```

**Why:** Decouples reviews from orders; customers can rate without purchase (if business logic allows).

---

### Normalization Proof (3NF)

| Level | Definition | Our Schema |
|-------|-----------|-----------|
| **1NF** | All columns atomic (no repeating groups) | ✅ No multi-valued columns; order_items table handles "many items per order" |
| **2NF** | No partial dependencies | ✅ order_items.unit_price depends on (order_id, product_id), not just product_id |
| **3NF** | No transitive dependencies | ✅ orders.total_amount is not computer from order_items (which would transitively depend on product prices) |

---

## 2. JDBC: Raw Data Access with Transactions

### OrderJdbcDao: Transaction Pattern

```java
public class OrderJdbcDao {
    private DataSource dataSource;  // HikariCP pool

    public void createOrder(PlaceOrderRequest request) throws SQLException {
        Connection conn = null;
        PreparedStatement pstmtOrder = null;
        PreparedStatement pstmtItem = null;
        PreparedStatement pstmtStock = null;

        try {
            // 1. ACQUIRE CONNECTION from pool
            conn = dataSource.getConnection();
            
            // 2. START TRANSACTION (disable autocommit)
            conn.setAutoCommit(false);
            
            // 3. INSERT order
            pstmtOrder = conn.prepareStatement(
                "INSERT INTO orders (customer_id, total_amount, status, order_date) " +
                "VALUES (?, ?, 'PENDING', NOW())",
                Statement.RETURN_GENERATED_KEYS);
            pstmtOrder.setInt(1, request.getCustomerId());
            pstmtOrder.setBigDecimal(2, request.getTotalAmount());
            pstmtOrder.executeUpdate();
            
            // Get the generated order_id
            ResultSet rsOrder = pstmtOrder.getGeneratedKeys();
            rsOrder.next();
            int orderId = rsOrder.getInt(1);
            
            // 4. INSERT order items and UPDATE stock (all-or-nothing)
            for (OrderItemDto item : request.getItems()) {
                // INSERT order_item
                pstmtItem = conn.prepareStatement(
                    "INSERT INTO order_items (order_id, product_id, quantity, unit_price) " +
                    "VALUES (?, ?, ?, ?)");
                pstmtItem.setInt(1, orderId);
                pstmtItem.setInt(2, item.getProductId());
                pstmtItem.setInt(3, item.getQuantity());
                pstmtItem.setBigDecimal(4, item.getUnitPrice());
                pstmtItem.executeUpdate();
                
                // UPDATE product stock
                pstmtStock = conn.prepareStatement(
                    "UPDATE products SET stock = stock - ? WHERE id = ?");
                pstmtStock.setInt(1, item.getQuantity());
                pstmtStock.setInt(2, item.getProductId());
                pstmtStock.executeUpdate();
            }
            
            // 5. COMMIT TRANSACTION (persist all changes)
            conn.commit();
            System.out.println("Order " + orderId + " successfully placed");
            
        } catch (SQLException e) {
            // 6. ROLLBACK on error (undo all changes)
            if (conn != null) {
                conn.rollback();  // All INSERTs/UPDATEs are undone
            }
            throw e;
        } finally {
            // 7. RELEASE resources (connection returns to pool)
            if (pstmtOrder != null) pstmtOrder.close();
            if (pstmtItem != null) pstmtItem.close();
            if (pstmtStock != null) pstmtStock.close();
            if (conn != null) conn.close();  // Returns to pool, not destroyed
        }
    }
}
```

### Why This Matters

**Scenario 1: Success**
```
↓ conn.setAutoCommit(false)
  [Lock rows in orders, order_items, products]
↓ INSERT order
  [Order row created]
↓ FOR EACH item: INSERT + UPDATE stock
  [All item rows created, stock decremented]
↓ conn.commit()
  [RELEASE locks, persist ALL changes]
↓ Database state: order complete with items and stock updated
```

**Scenario 2: Error (e.g., stock unavailable)**
```
↓ conn.setAutoCommit(false)
  [Lock rows]
↓ INSERT order
  [Order row created in memory]
↓ FOR EACH item: 
  ↓ INSERT item #1 → success
  ↓ INSERT item #2 → success
  ↓ UPDATE stock for item #3 → FAILS (stock < qty)
    throw SQLException
↓ catch block catches exception
↓ conn.rollback()
  [UNDO: order deleted, items deleted, stock restored]
↓ Database state: as if transaction never happened
```

**Why Not Just autocommit=true (DEFAULT)?**
```java
// ❌ WRONG (autocommit=true):
conn.setAutoCommit(true);
pstmtOrder.executeUpdate();       // Immediately persisted
pstmtItem.executeUpdate();        // Immediately persisted
throw new SQLException("Stock unavailable");
// Result: Order exists without items! ❌ Inconsistent state
```

---

## 3. PreparedStatement vs Statement (Security)

### The Vulnerability: SQL Injection

#### ❌ String Concatenation (Vulnerable)

```java
String country = request.getParameter("country");
// If country = "USA' OR '1'='1"
String sql = "SELECT * FROM customers WHERE country = '" + country + "'";
// Becomes: "SELECT * FROM customers WHERE country = 'USA' OR '1'='1'"
// Result: Returns ALL customers!

// If country = "USA'; DROP TABLE orders; --"
// Becomes: "SELECT * FROM customers WHERE country = 'USA'; DROP TABLE orders; --"
// Result: Returns USA customers AND DELETES orders table! ❌
```

#### ✅ Parameterized Query (Safe)

```java
String country = request.getParameter("country");
String sql = "SELECT * FROM customers WHERE country = ?";
PreparedStatement pstmt = conn.prepareStatement(sql);
pstmt.setString(1, country);  // ← Parameter binding

// Even if country = "USA' OR '1'='1"
// SQL compiled as: "SELECT * FROM customers WHERE country = ?"
// Binding: country = 'USA\' OR \'1\'=\'1' (literal string, escaped)
// Query executes: WHERE country = 'USA\' OR \'1\'=\'1' (no match found)
// Result: Empty result set (safe!) ✅
```

### How Binding Works

```
String sql = "SELECT * FROM orders WHERE customer_id = ? AND status = ?";
PreparedStatement pstmt = conn.prepareStatement(sql);

pstmt.setInt(1, 123);         // ? #1 = 123 (integer)
pstmt.setString(2, "PENDING"); // ? #2 = 'PENDING' (string, auto-escaped)

// Execution:
// Step 1: Compile SQL → "SELECT * FROM orders WHERE customer_id = 123 AND status = 'PENDING'"
// Step 2: Execute compiled query
// Result: MySQL never sees '?' as SQL code, always as literal value
```

**Key Difference:**
- **Statement:** SQL assembled as string FIRST, then sent to DB (user input mixed with code)
- **PreparedStatement:** SQL structure sent FIRST, then parameters sent separately (user input never mixed with code)

---

## 4. HikariCP Connection Pooling

### The Problem It Solves

```
❌ WITHOUT pooling (create new connection per request):
Request 1: (1 sec) CREATE connection → Query → DESTROY connection
Request 2: (1 sec) CREATE connection → Query → DESTROY connection
Request 3: (1 sec) CREATE connection → Query → DESTROY connection
Total: 3 requests × 1 sec = 3 seconds

✅ WITH pooling (reuse pre-created connections):
Startup: CREATE 10 connections (once)
Request 1: (50 ms) BORROW connection → Query → RETURN connection
Request 2: (50 ms) BORROW connection → Query → RETURN connection
Request 3: (50 ms) BORROW connection → Query → RETURN connection
Total: 3 requests × 50 ms = 150 ms
Speedup: 20x faster!
```

### Pool Configuration (application.properties)

```properties
# Pool size limits
spring.datasource.hikari.maximum-pool-size=10
  └─ Never more than 10 concurrent database connections

spring.datasource.hikari.minimum-idle=2
  └─ Always keep 2 connections ready (faster first request)

# Connection lifecycle
spring.datasource.hikari.idle-timeout=30000
  └─ Close idle connection after 30 sec (free up DB resources)

spring.datasource.hikari.connection-timeout=20000
  └─ Wait max 20 sec for available connection (prevent hangs)

spring.datasource.hikari.max-lifetime=1800000
  └─ Close connection after 30 min lifetime (prevent stale DB state)
```

### Pool Behavior Under Load

```
Requests: ────────────────────────────────────────────
Time:     0s   1s   2s   3s   4s   5s

At 0s: Request #1 arrives
  Pool has 2 idle conns
  → Acquire Conn 1 (50ms)
  → Execute query (200ms)
  → Return Conn 1 to pool
  Total time: 250ms

At 0.5s: Request #2 arrives (while #1 still running)
  Pool has 1 idle conn (Conn 1 is active)
  → Acquire Conn 2 (50ms)
  → Execute query (200ms)
  → Return Conn 2 to pool
  Total time: 250ms

At 1s: Request #3 arrives (while #1,#2 running)
  Pool has 0 idle conns (all 2 are active)
  → Create new Conn 3 (still < 10 max)
  → Acquire Conn 3 (50ms)
  → Execute query (200ms)
  → Return Conn 3 to pool
  Total time: 250ms

...

At 9s: Request #10 arrives
  Pool has 10 active, 0 idle
  → WAIT for next connection to be returned
  → After 2s, Conn 1 returned to pool
  → Acquire Conn 1 (50ms)
  → Execute query (200ms)
  → Return Conn 1 to pool
  Total time: 2250ms ← Queued!

At 20s: Request #11 arrives, NO connection available after 20s timeout
  → Throw connection-timeout exception
  → Request fails
```

**Key Insight:** Pool prevents both exhaustion and thrashing.

---

## 5. SQL Query Patterns (Generic)

### Pattern 1: Simple SELECT with WHERE

```sql
SELECT id, name, price FROM products
WHERE category_id = 5 AND stock > 0
ORDER BY price DESC
LIMIT 10;

-- Index on category_id makes "WHERE category_id = 5" fast
```

### Pattern 2: INNER JOIN (Products in Order)

```sql
SELECT o.id, o.order_date, p.name, oi.quantity
FROM orders o
INNER JOIN order_items oi ON o.id = oi.order_id
INNER JOIN products p ON oi.product_id = p.id
WHERE o.customer_id = 123
ORDER BY o.order_date DESC;

-- Execution: Find orders with FK index → Find items → Find products
```

### Pattern 3: LEFT JOIN (Customers with/without orders)

```sql
SELECT c.id, c.name, COUNT(o.id) as order_count
FROM customers c
LEFT JOIN orders o ON c.id = o.customer_id
GROUP BY c.id
ORDER BY order_count DESC;

-- Returns ALL customers, even those with 0 orders (LEFT JOIN)
-- INNER JOIN would only return customers who ordered
```

### Pattern 4: GROUP BY with HAVING

```sql
SELECT 
  c.country,
  COUNT(DISTINCT o.id) as total_orders,
  SUM(o.total_amount) as revenue
FROM customers c
INNER JOIN orders o ON c.id = o.customer_id
GROUP BY c.country
HAVING COUNT(DISTINCT o.id) > 5
ORDER BY revenue DESC;

-- WHERE filters rows BEFORE grouping
-- HAVING filters groups AFTER aggregation
```

### Pattern 5: Subquery (Scalar subquery)

```sql
SELECT 
  p.name,
  p.price,
  (SELECT COUNT(*) FROM order_items WHERE product_id = p.id) as times_ordered
FROM products p
WHERE p.price > (SELECT AVG(price) FROM products);

-- Inner query runs for each row (slow) or cached (optimized by DB engine)
```

### Pattern 6: Window Function (Rank)

```sql
SELECT 
  p.name,
  p.price,
  RANK() OVER (ORDER BY p.price DESC) as price_rank,
  ROW_NUMBER() OVER (ORDER BY p.price DESC) as row_num
FROM products p;

-- Every row gets a rank without aggregating
-- LAG/LEAD show previous/next values
```

---

## 6. Domain-Specific Queries (Business Intelligence)

### Revenue by Country

```sql
SELECT 
  c.country,
  COUNT(DISTINCT o.id) as num_orders,
  SUM(o.total_amount) as total_revenue,
  AVG(o.total_amount) as avg_order_value,
  MAX(o.total_amount) as max_order
FROM customers c
INNER JOIN orders o ON c.id = o.customer_id
WHERE o.order_date >= DATE_SUB(NOW(), INTERVAL 1 YEAR)
GROUP BY c.country
ORDER BY total_revenue DESC;
```

**Use Case:** "Which countries are our top revenue generators?"
**Visualization:** Bar chart of revenue by country

### Customer Lifetime Value (CLV)

```sql
SELECT 
  c.id,
  c.name,
  c.email,
  COUNT(DISTINCT o.id) as lifetime_orders,
  SUM(o.total_amount) as lifetime_spend,
  MIN(o.order_date) as first_order_date,
  MAX(o.order_date) as last_order_date,
  DATEDIFF(MAX(o.order_date), MIN(o.order_date)) as days_as_customer
FROM customers c
LEFT JOIN orders o ON c.id = o.customer_id
GROUP BY c.id
ORDER BY lifetime_spend DESC;
```

**Use Case:** "Who are our most valuable customers? Who haven't ordered in 6+ months?"
**Insight:** Identify churn risk and high-value segments

### Product Segmentation (High/Low Movers)

```sql
SELECT 
  p.name,
  p.category_id,
  COUNT(oi.order_id) as times_sold,
  SUM(oi.quantity) as total_units_sold,
  SUM(oi.quantity * oi.unit_price) as total_revenue,
  AVG(oi.unit_price) as avg_price
FROM products p
LEFT JOIN order_items oi ON p.id = oi.product_id
GROUP BY p.id
ORDER BY total_units_sold DESC;
```

**Use Case:** "Which products are bestsellers? Which are duds?"
**Action:** Promote bestsellers, discount duds, or discontinue

---

## 7. Indexing Strategy

### Single Indexes

| Column | Reason |
|--------|--------|
| `customers.country` | "Find all customers in India" (WHERE clause) |
| `customers.email` | "Find customer by email" (lookup) |
| `products.category_id` | "Find all products in category X" |
| `orders.customer_id` | "Find all orders by customer" |
| `orders.order_date` | "Find orders between dates" (partitioning aware) |
| `order_items.product_id` | "Find all orders containing product X" |

### Composite Indexes

```sql
INDEX idx_customer_date (customer_id, order_date)
-- Optimizes: "Find all orders by customer IN the last 30 days"
-- First filter by customer, then by date within those rows
```

### When NOT to Index

```sql
❌ Indexing low-cardinality columns (gender: M/F, status: ACTIVE/INACTIVE)
   → Index lookup nearly as expensive as full table scan

❌ Indexing TEXT columns (description, comment)
   → Index size explodes; full-text search better

❌ Indexing rarely-queried columns
   → Index maintenance cost > benefit
```

---

## 8. Partitioning (Table Partitioning by Range)

### Without Partitioning

```sql
SELECT * FROM orders WHERE YEAR(order_date) = 2024
-- MySQL scans ALL order rows -> filters in MySQL -> returns matches
-- If table has 10M rows (all years), must scan all 10M
```

### With RANGE Partitioning

```sql
PARTITION BY RANGE (YEAR(order_date)) (
  PARTITION p_2020 VALUES LESS THAN (2021),  -- rows 2020 and earlier
  PARTITION p_2021 VALUES LESS THAN (2022),  -- rows 2021
  PARTITION p_2022 VALUES LESS THAN (2023),  -- rows 2022
  PARTITION p_2023 VALUES LESS THAN (2024),  -- rows 2023
  PARTITION p_2024 VALUES LESS THAN (2025),  -- rows 2024
  PARTITION p_2025 VALUES LESS THAN (2026),  -- rows 2025
  PARTITION p_2026 VALUES LESS THAN (2027),  -- rows 2026
  PARTITION p_future VALUES LESS THAN MAXVALUE -- rows 2027+
);

SELECT * FROM orders WHERE YEAR(order_date) = 2024
-- MySQL: "2024 falls in p_2024 partition"
-- Scans ONLY p_2024 partition (~1M rows, not 10M)
-- Result: 10x faster!
```

**Cost-Benefit:**
- ✅ Date-range queries 10x faster
- ✅ Easier maintenance (drop old partitions instead of deleting rows)
- ❌ Partition pruning only works when WHERE clause is on partitioning column
- ❌ Adds complexity (DDL statements needed to create/manage partitions)

---

## 9. Docker Multi-Stage Build

### Dockerfile Stages

#### Stage 1: Builder (Maven)
```dockerfile
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /app
COPY pom.xml .
RUN mvn -q -e dependency:go-offline          # Fetch deps once (cached layer)
COPY src ./src
RUN mvn -q -e clean package -DskipTests      # Compile & package
# Result: /app/target/ecommerce-order-system-1.0.0.jar
```

- Image size: ~800 MB (Maven + JDK + source code + compiled classfiles)
- BUT: Only used as intermediate; not shipped to production

#### Stage 2: Runtime (JRE)
```dockerfile
FROM eclipse-temurin:17-jre                  # Start fresh with ONLY JRE
WORKDIR /app
COPY --from=build /app/target/ecommerce-order-system-1.0.0.jar app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
```

- Image size: ~450 MB (JRE only, no Maven, no source, no Maven cache)
- This is what's shipped; 40% smaller than if we shipped Stage 1

### Why Multi-Stage?

```
Single-stage build (❌ BAD):
FROM maven:3.9
COPY pom.xml .
RUN mvn clean package
COPY src ./src
ENTRYPOINT ["java", "-jar", "target/*.jar"]
Final image: 800 MB (includes Maven, dependencies, source code)

Multi-stage build (✅ GOOD):
Stage 1: Build with Maven → produces JAR
Stage 2: Copy ONLY JAR, run with JRE → 450 MB (40% smaller)
```

---

## Last Updated: June 2026
