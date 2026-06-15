# Architecture & Data Flow Diagrams

## 1. System Architecture (Docker Compose)

```
┌─────────────────────────────────────────────────────────────────┐
│                     Developer's Machine                         │
│                                                                 │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │             docker-compose up --build                    │  │
│  └──────────────────────────────────────────────────────────┘  │
│                              │                                   │
│        ┌─────────────────────┴─────────────────────┐             │
│        │                                           │             │
│        ↓                                           ↓             │
│  ┌─────────────────────────┐           ┌───────────────────┐   │
│  │   MySQL 8 Container     │           │  Spring Boot App  │   │
│  │   (ecommerce-mysql)     │◄──────────│  (ecommerce-app)  │   │
│  │                         │  depends  │   Port: 8080      │   │
│  │  • Loads schema         │  on       │                   │   │
│  │  • Seeds data           │  healthy  ├───────────────────┤   │
│  │  • Health check active  │           │  REST API         │   │
│  │  • Port: 3306           │           │  Controllers      │   │
│  │  • Data volume         │           │  Services         │   │
│  └─────────────────────────┘           │  Repositories    │   │
│                                         │  DAOs            │   │
│                                         └───────────────────┘   │
│                                                │                │
│                                         ┌──────┴──────┐         │
│                                         │ HikariCP    │         │
│                                         │ Connection  │         │
│                                         │ Pool (10)   │         │
│                                         └─────────────┘         │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

## 2. Layered Architecture (Request Flow)

```
HTTP Request
    │
    ↓
┌─────────────────────────────────────────┐
│     REST CONTROLLER LAYER               │
│  CatalogController.getProducts()        │
│  OrderController.placeOrder()           │
│  JdbcDemoController.compareApproaches() │
└─────────────────────────────────────────┘
    │
    ├──────────────┐
    │              │
    ↓              ↓
┌─────────────────────────────────────────┐  ┌───────────────────┐
│   SERVICE LAYER                         │  │  BUSINESS LOGIC   │
│   EcommerceService                      │  │  • Price calc     │
│   • Orchestrates DAOs                   │  │  • Validation     │
│   • Business rules                      │  │  • Transactions   │
└─────────────────────────────────────────┘  └───────────────────┘
    │
    ├────┬────────────────────┬──────────────┐
    │    │                    │              │
    ↓    ↓                    ↓              ↓
┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐
│  REPOSITORY  │  │  REPOSITORY  │  │  REPOSITORY  │  │   DAO LAYER  │
│  (JPA)       │  │  (JPA)       │  │  (JPA)       │  │  (Raw JDBC)  │
│              │  │              │  │              │  │              │
│ Customer     │  │ Order        │  │ Product      │  │ OrderJdbcDao │
│ Repository   │  │ Repository   │  │ Repository   │  │ • Txns       │
└──────────────┘  └──────────────┘  └──────────────┘  └──────────────┘
    │                  │                  │                  │
    └──────────────────┼──────────────────┼──────────────────┘
                       │
                       ↓
    ┌──────────────────────────────────────────┐
    │         DATA ACCESS LAYER                │
    │         Hibernate + HikariCP             │
    └──────────────────────────────────────────┘
                       │
                       ↓
    ┌──────────────────────────────────────────┐
    │            MySQL 8 (InnoDB)              │
    │  Tables, Indexes, Partitions, Constraints
    └──────────────────────────────────────────┘
```

## 3. Database Schema (Entity-Relationship)

```
┌──────────────────────┐
│    CATEGORIES        │
├──────────────────────┤
│ id (PK)              │
│ name                 │
│ parent_id (FK self)  │◄─────────────────────────┐
└──────────────────────┘                          │
        │ 1                                        │ N
        │                                          │
        │ N                                        │
        │                                    ┌─────┴─────────┐
        ↓                                     │               │
┌──────────────────────┐            (hierarchy)              │
│     PRODUCTS         │                                      │
├──────────────────────┤                                      │
│ id (PK)              │                                      │
│ name                 │                                      │
│ price                │                                  ┌───┴────────────────┐
│ stock                │                                  │  E.g., Electronics │
│ category_id (FK)     │───────────────────────────────→ │    ├─ Phones       │
└──────────────────────┘                                  │    ├─ Laptops      │
        │ 1                                               │    └─ Tablets      │
        │                                                 └────────────────────┘
        │ N
        │
        ↓
┌──────────────────────────┐
│     ORDER_ITEMS          │  (Junction table: many-to-many)
├──────────────────────────┤
│ order_id (FK, PK)        │
│ product_id (FK, PK)      │
│ quantity                 │
│ unit_price (snapshot)    │
└──────────────────────────┘
        │ N                1
        │                 │
        └────────┬────────┘
                 │
        ┌────────┴────────┐
        │                 │
        ↓                 ↓
┌──────────────────────┐  ┌──────────────────────┐
│       ORDERS         │  │    CUSTOMERS         │
├──────────────────────┤  ├──────────────────────┤
│ id (PK)              │  │ id (PK)              │
│ customer_id (FK)     │◄─│ name                 │
│ total_amount         │  │ email (UNIQUE)       │
│ order_date           │  │ country              │
│ status (ENUM)        │  │ created_at           │
│ PARTITION BY YEAR()  │  └──────────────────────┘
└──────────────────────┘
        │ 1
        │
        │ N
        │
        ↓
┌──────────────────────┐
│      PAYMENTS        │
├──────────────────────┤
│ id (PK)              │
│ order_id (FK)        │
│ amount               │
│ status               │
│ payment_date         │
└──────────────────────┘

N:1 – Each customer has many orders
1:N – Each order has one payment record
1:N – Each category has many products
M:M (via junction) – Products ↔ Orders
1:N (self-ref) – Categories can have parent categories
```

## 4. Request Flow: Place an Order

```
┌─────────────────────────────────────────────────────────────┐
│ Client sends POST /api/orders                               │
│ {                                                           │
│   "customerId": 1,                                          │
│   "items": [{"productId": 1, "quantity": 2}, ...]          │
│ }                                                           │
└─────────────────────────────────────────────────────────────┘
                        │
                        ↓
┌─────────────────────────────────────────────────────────────┐
│ OrderController.placeOrder()                                │
│ → Validate request (customer exists, items valid)           │
│ → Call EcommerceService.placeOrder()                        │
└─────────────────────────────────────────────────────────────┘
                        │
                        ↓
┌─────────────────────────────────────────────────────────────┐
│ EcommerceService.placeOrder()                               │
│ → Fetch customer from CustomerRepository (JPA)              │
│ → Check product availability from ProductRepository (JPA)   │
│ → Call OrderJdbcDao.createOrder()                           │
└─────────────────────────────────────────────────────────────┘
                        │
                        ↓
┌─────────────────────────────────────────────────────────────┐
│ OrderJdbcDao.createOrder()  [RAW JDBC - TRANSACTIONAL]      │
│                                                             │
│ Connection conn = dataSource.getConnection();               │
│ conn.setAutoCommit(false);         ← Start transaction      │
│                                                             │
│ INSERT INTO orders (customer_id, total_amount, order_date)  │
│ → Get order_id                                              │
│                                                             │
│ FOR EACH item:                                              │
│   INSERT INTO order_items (order_id, product_id, qty, ...) │
│   UPDATE products SET stock = stock - qty                   │
│                                                             │
│ conn.commit();                     ← All-or-nothing        │
│ (If error: conn.rollback())                                │
└─────────────────────────────────────────────────────────────┘
                        │
                        ↓
            ┌───────────────────────┐
            │  MySQL Transaction    │
            │                       │
            │  LOCK row in orders   │
            │  LOCK rows in products │
            │  INSERT + UPDATE      │
            │  COMMIT (ACID)        │
            │  RELEASE locks        │
            └───────────────────────┘
                        │
                        ↓
┌─────────────────────────────────────────────────────────────┐
│ Response to client:                                         │
│ {                                                           │
│   "orderId": 101,                                           │
│   "status": "PENDING",                                      │
│   "totalAmount": 250.00,                                    │
│   "itemCount": 3                                            │
│ }                                                           │
└─────────────────────────────────────────────────────────────┘
```

## 5. SQL Query Example: Revenue by Country

```
REQUEST:
curl "http://localhost:8080/api/orders/reports/revenue-by-country"

CONTROLLER:
OrderController.getRevenueByCountry()
  → Call EcommerceService.fetchRevenueReport()
    → Execute SQL query via OrderJdbcDao or Repository

SQL QUERY (simplified from sql/04_queries_domain.sql):
┌───────────────────────────────────────────────────────────────┐
│ SELECT                                                        │
│   c.country,                          ← GROUP BY this        │
│   COUNT(DISTINCT o.id) as order_count,                       │
│   SUM(o.total_amount) as total_revenue,                      │
│   AVG(o.total_amount) as avg_order_value                     │
│ FROM customers c                                             │
│ INNER JOIN orders o ON c.id = o.customer_id                 │
│ WHERE o.order_date >= DATE_SUB(NOW(), INTERVAL 1 YEAR)  ← Filter │
│ GROUP BY c.country                    ← Aggregation         │
│ ORDER BY total_revenue DESC            ← Sort by revenue    │
│ LIMIT 10;                              ← Top 10 countries   │
└───────────────────────────────────────────────────────────────┘

EXECUTION FLOW:
1. MySQL scans customers table (use index on country)
2. JOIN with orders table (use FK index)
3. WHERE filter by order_date (use range index on order_date)
4. GROUP BY country (aggregate in-memory)
5. ORDER BY total_revenue DESC
6. LIMIT 10

RESULT:
┌─────────────┬──────────────┬────────────────┬────────────────┐
│ country     │ order_count  │ total_revenue  │ avg_order_value│
├─────────────┼──────────────┼────────────────┼────────────────┤
│ USA         │ 45           │ $45,620.50     │ $1,013.79      │
│ India       │ 32           │ $28,450.25     │ $888.45        │
│ UK          │ 28           │ $24,310.10     │ $867.50        │
│ ...         │ ...          │ ...            │ ...            │
└─────────────┴──────────────┴────────────────┴────────────────┘

Response JSON sent to client:
{
  "reportDate": "2026-06-15",
  "totalCountries": 3,
  "data": [
    {"country":"USA","orderCount":45,"totalRevenue":45620.50,...},
    {"country":"India","orderCount":32,"totalRevenue":28450.25,...},
    ...
  ]
}
```

## 6. Connection Pool Lifecycle

```
Application Start
    │
    ↓
HikariCP Initializes Pool
    │
    ├─→ Create 2 minimum-idle connections  [min_idle=2]
    ├─→ Create up to 10 total connections [maximum-pool-size=10]
    └─→ Monitor connections every 30 sec
    
┌──────────────────────────────────────────────────────┐
│          CONNECTION POOL (HikariCP)                  │
│                                                      │
│  Idle Queue (ready to use)                          │
│  ┌──────────────────────────────────────┐           │
│  │ [Conn 1] [Conn 2] [Conn 3]           │ ← 3 idle  │
│  └──────────────────────────────────────┘           │
│                                                      │
│  Active Connections (in-use)                        │
│  ┌──────────────────────────────────────┐           │
│  │ [Conn 4 → Thread A] [Conn 5 → B]     │ ← 2 active│
│  └──────────────────────────────────────┘           │
│                                                      │
│  Waiting Threads (no connection available)          │
│  None (pool not saturated yet)                      │
└──────────────────────────────────────────────────────┘

When API receives request:
1. Request thread → Calls dataSource.getConnection()
2. HikariCP checks: Any idle connections?
   → YES: Assign Conn 1 to thread (0 wait)
   → NO: Create new connection (if < 10) or wait (20 sec timeout)
3. Thread executes query
4. dataSource.close() → Returns connection to idle pool
5. After 30 sec idle → Connection closed (reclaimed)
6. After 30 min lifetime → Connection closed regardless (max-lifetime)
```

## 7. SQL Injection: Safe vs Unsafe

```
UNSAFE: String Concatenation (Statement)
═════════════════════════════════════════

Code:
  String country = request.getParam("country");
  String sql = "SELECT * FROM customers WHERE country = '" + country + "'";
  Statement stmt = conn.createStatement();
  ResultSet rs = stmt.executeQuery(sql);

Benign Input:
  country = "USA"
  SQL: SELECT * FROM customers WHERE country = 'USA'
  Result: ✅ Returns USA customers

MALICIOUS Input:
  country = "' OR '1'='1'; DROP TABLE orders; --"
  SQL: SELECT * FROM customers WHERE country = '' OR '1'='1'; DROP TABLE orders; --'
  Result: ❌ Returns ALL customers, then DELETES orders table!


SAFE: Parameterized Query (PreparedStatement)
═════════════════════════════════════════════

Code:
  String country = request.getParam("country");
  String sql = "SELECT * FROM customers WHERE country = ?";
  PreparedStatement pstmt = conn.prepareStatement(sql);
  pstmt.setString(1, country);  ← Parameter binding
  ResultSet rs = pstmt.executeQuery();

Benign Input:
  country = "USA"
  SQL compiled: SELECT * FROM customers WHERE country = ? 
  Bound value: country = 'USA' (as string literal, NOT code)
  Result: ✅ Returns USA customers

MALICIOUS Input:
  country = "' OR '1'='1'; DROP TABLE orders; --"
  SQL compiled: SELECT * FROM customers WHERE country = ?
  Bound value: country = ''' OR '1'='1'; DROP TABLE orders; --' (escaped as string)
  Query executed: SELECT * FROM customers WHERE country = ''' OR '1'='1'; DROP TABLE orders; --'
  Result: ✅ Looks for literal string match → No rows found (no DROP)
```

## 8. Partitioning: Speed Up Date-Range Queries

```
BEFORE PARTITIONING:
┌─────────────────────────────────────────────────┐
│        ORDERS TABLE (1M rows)                   │
│  (All 2020–2026 orders in one big file)         │
│                                                 │
│  For "SELECT * FROM orders WHERE YEAR(...) = 2024"
│  MySQL must scan ALL 1M rows              │
└─────────────────────────────────────────────────┘
     Scan: ████████████████████████ 100k rows/sec

AFTER PARTITIONING BY YEAR(order_date):
┌─────────────────────────────────────────────────┐
│          ORDERS TABLE (PARTITIONED)             │
│  ┌──────────────────────────┐                   │
│  │ Partition 2020  (100k) ✓ │ ← Ignored        │
│  └──────────────────────────┘                   │
│  ┌──────────────────────────┐                   │
│  │ Partition 2021  (120k) ✓ │ ← Ignored        │
│  └──────────────────────────┘                   │
│  ┌──────────────────────────┐                   │
│  │ Partition 2023  (150k) ✓ │ ← Ignored        │
│  └──────────────────────────┘                   │
│  ┌──────────────────────────┐                   │
│  │ Partition 2024  (200k) ★ │ ← Scanned only!  │
│  └──────────────────────────┘                   │
│  ┌──────────────────────────┐                   │
│  │ Partition 2025  (250k) ✓ │ ← Ignored        │
│  └──────────────────────────┘                   │
│  ┌──────────────────────────┐                   │
│  │ Partition 2026  (180k) ✓ │ ← Ignored        │
│  └──────────────────────────┘                   │
│                                                 │
│  For "SELECT * FROM orders WHERE YEAR(...) = 2024"
│  MySQL scans ONLY 2024 partition         │
└─────────────────────────────────────────────────┘
     Scan: ████████ 200k rows/sec (4x faster!)

sql/01_schema.sql includes:
PARTITION BY RANGE (YEAR(order_date)) (
  PARTITION p_2020 VALUES LESS THAN (2021),
  PARTITION p_2021 VALUES LESS THAN (2022),
  PARTITION p_2022 VALUES LESS THAN (2023),
  PARTITION p_2023 VALUES LESS THAN (2024),
  PARTITION p_2024 VALUES LESS THAN (2025),
  PARTITION p_2025 VALUES LESS THAN (2026),
  PARTITION p_2026 VALUES LESS THAN (2027),
  PARTITION p_future VALUES LESS THAN MAXVALUE
)
```

---

## Document Purpose

These diagrams help explain:
- **System Architecture** → What's containerized and how services communicate
- **Layered Design** → Controller → Service → Repository/DAO → Database
- **Database Schema** → Tables, relationships, cardinalities
- **Request Flow** → How a complete HTTP request is processed
- **Performance** → Connection pooling, partitioning, indexing
- **Security** → SQL injection risks and safe practices

Use these visuals in your presentation to illustrate concepts clearly to non-technical and technical audiences alike.
