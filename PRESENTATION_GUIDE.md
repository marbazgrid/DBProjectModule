# E-Commerce Order Management System — Presentation Guide

## 📋 Executive Summary

This is a **comprehensive capstone project** demonstrating all database engineering concepts covered in a Java internship. It showcases:

- ✅ **Docker & Containerization** – Multi-stage build, docker-compose orchestration
- ✅ **Relational Database Design** – Normalized schema (3NF), foreign keys, constraints
- ✅ **SQL Expertise** – Generic queries (JOINs, GROUP BY, window functions) + domain-specific reporting
- ✅ **JDBC Programming** – Statement vs PreparedStatement, transaction handling, connection pooling (HikariCP)
- ✅ **REST API** – Spring Boot endpoints demonstrating CRUD operations and reporting
- ✅ **Performance Engineering** – Indexing, partitioning, connection pool metrics

**Tech Stack:** Java 17 • Spring Boot 3.2 • MySQL 8 (InnoDB) • HikariCP • Maven • Docker

---

## 🎯 Project Scope: What This Demonstrates

| Concept | Location | What It Shows |
|---------|----------|---------------|
| **Docker Multi-Stage Build** | `Dockerfile` | Efficient image layering: Maven build + slim JRE runtime |
| **Docker Compose Orchestration** | `docker-compose.yml` | MySQL + Spring Boot services, auto-init, health checks |
| **Database Schema Design** | `sql/01_schema.sql` + `docs/RELATIONAL_MODEL.md` | 7 tables, normalization, PKs, FKs, constraints, indexes |
| **SQL: Generic Queries** | `sql/03_queries_generic.sql` | SELECT, JOIN, GROUP BY, subqueries, window functions, UNION |
| **SQL: Domain Queries** | `sql/04_queries_domain.sql` | Business reports: revenue, CLV, AOV, segmentation, partitioning |
| **JDBC: Unsafe vs Safe** | `jdbc/StatementVsPreparedStatementDemo.java` | String concatenation (SQL injection risk) vs parameterized queries |
| **JDBC: DAO Pattern** | `jdbc/OrderJdbcDao.java` | Raw JDBC DAO with transaction management, integrated into REST API |
| **Connection Pooling** | `application.properties` + `jdbc/ConnectionPoolInspector.java` | HikariCP config, metrics, thread-pool exercise |
| **REST API Design** | `controller/` | Layered architecture: Controller → Service → Repository/DAO |
| **Data Seeding** | `sql/02_seed.sql` | ~50 sample customers, products, orders for demo queries |

---

## 🏗️ Architecture Overview

### Layered Architecture

```
┌─────────────────────────────────────────────────┐
│           REST Controllers                      │
│  (/api/catalog, /api/orders, /api/jdbc)         │
└─────────────────────────────────────────────────┘
                      ↓
┌─────────────────────────────────────────────────┐
│           Service Layer                         │
│  (EcommerceService: business logic)             │
└─────────────────────────────────────────────────┘
                      ↓
┌──────────────────────────────────────────────────────┐
│  Data Access Layer                                   │
│  ┌────────────────────────┐  ┌────────────────────┤
│  │  Spring Data JPA        │  │  Raw JDBC DAOs     │
│  │  (Repositories)         │  │  (OrderJdbcDao)    │
│  └────────────────────────┘  └────────────────────┤
└──────────────────────────────────────────────────────┘
                      ↓
┌─────────────────────────────────────────────────┐
│        MySQL 8 (InnoDB)                         │
│  (Schema, indexes, partitions, constraints)     │
└─────────────────────────────────────────────────┘
```

### Database Schema (7 Tables)

```
categories ──1──┬─→ N── categories (self-ref, tree structure)
               N
               │
           products ──1──┬─→ N── order_items ──N─→ 1── orders
                        N                              ↓ 1
                        │                              N
                    reviews ◄────────────── customers
                        N                        ↑ 1
                                                 │ N
                                            payments
```

**Key Tables:**

| Table | Purpose | Notable Features |
|-------|---------|------------------|
| `categories` | Product taxonomy | Self-referencing FK (parent_id) for hierarchy |
| `customers` | Buyers | Indexed on country/email; partitions by geography |
| `products` | Saleable items | FK to categories; stock tracking; pricing |
| `orders` | Order headers | **PARTITIONED BY YEAR(order_date)** for pruning |
| `order_items` | Line items | Composite PK (order_id, product_id); unit_price snapshot |
| `payments` | Payment records | 1:N with orders (supports retries/partial payments) |
| `reviews` | Customer ratings | Unique (product_id, customer_id); 1–5 star scale |

---

## 🚀 How to Run (Quick Start)

### **Option A: Docker (Recommended – 1 command)**

Perfect for demos; everything is self-contained.

```bash
cd /Users/marbaz/Downloads/ecommerce-order-system
docker compose up --build
```

**What happens:**
1. MySQL 8 container starts
2. Waits for MySQL to be healthy (10 retries, ~30 seconds)
3. Auto-loads `sql/01_schema.sql` (schema + indexes) and `sql/02_seed.sql` (50 sample records)
4. Builds Spring Boot image (multi-stage: Maven build + JRE runtime)
5. App starts on `http://localhost:8080`

**Cleanup:**
```bash
docker compose down  # Stops containers, keeps mysql_data volume
docker compose down -v  # Also deletes data volume (full reset)
```

---

### **Option B: Local Execution (Manual – for development)**

Requires: Java 17, Maven 3.9+, MySQL 8 running locally.

#### Step 1: Set up MySQL

```bash
# Create schema and seed data
mysql -u root -p < sql/01_schema.sql
mysql -u root -p < sql/02_seed.sql

# Verify (optional)
mysql -u ecommerce_user -p ecommerce -e "SELECT COUNT(*) as customers FROM customers;"
```

#### Step 2: Update connection properties

Open `src/main/resources/application.properties`:

```properties
# If MySQL running locally on default port:
spring.datasource.url=jdbc:mysql://localhost:3306/ecommerce?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC
spring.datasource.username=ecommerce_user
spring.datasource.password=ecommerce_pass

# Or use environment variables:
# DB_HOST, DB_PORT, DB_USER, DB_PASSWORD
```

#### Step 3: Start the app

```bash
mvn clean spring-boot:run
```

API will be available at `http://localhost:8080`

---

## 🔌 API Endpoints (Try These)

### **Catalog Endpoints (JPA-based reads)**

```bash
# 1. Get all products
curl "http://localhost:8080/api/catalog/products"

# 2. Filter low-stock products (threshold: 50 units)
curl "http://localhost:8080/api/catalog/products/low-stock?threshold=50"

# 3. Get customers from a specific country
curl "http://localhost:8080/api/catalog/customers?country=India"
```

### **Order Management (Raw JDBC – demonstrates transactions)**

```bash
# Place an order (transactional: creates order + items in one batch)
curl -X POST http://localhost:8080/api/orders \
  -H "Content-Type: application/json" \
  -d '{
    "customerId": 1,
    "items": [
      {"productId": 1, "quantity": 2},
      {"productId": 3, "quantity": 1}
    ]
  }'

# Get revenue report by country (multi-table JOIN)
curl "http://localhost:8080/api/orders/reports/revenue-by-country"

# Get order details (with joined customer info)
curl "http://localhost:8080/api/orders/123"
```

### **JDBC Safety Demo (Statement vs PreparedStatement)**

```bash
# ❌ UNSAFE: String concatenation (vulnerable to SQL injection)
curl "http://localhost:8080/api/jdbc/statement?country=USA"

# ✅ SAFE: Parameterized query
curl "http://localhost:8080/api/jdbc/prepared?country=USA"

# Performance benchmark (1000 queries using each method)
curl -X POST "http://localhost:8080/api/jdbc/benchmark?rows=1000"
```

### **Connection Pool Metrics (HikariCP)**

```bash
# View pool stats (active connections, idle, pending)
curl "http://localhost:8080/api/jdbc/pool/stats"

# Exercise the pool: 50 concurrent connections
curl -X POST "http://localhost:8080/api/jdbc/pool/exercise?iterations=50"
```

---

## 📊 Running SQL Queries Manually

For in-depth analysis or showing query results to stakeholders, run SQL files directly:

### Generic Queries (SELECT, JOIN, GROUP BY, window functions)

```bash
mysql -u ecommerce_user -p ecommerce < sql/03_queries_generic.sql
```

**Sample queries in this file:**
- Basic SELECT, filtering, sorting
- INNER/LEFT/RIGHT JOINs
- GROUP BY aggregations (COUNT, SUM, AVG)
- HAVING clause (post-aggregation filtering)
- Subqueries (scalar, IN, EXISTS)
- Window functions (ROW_NUMBER, RANK, DENSE_RANK, LAG, LEAD)
- UNION / UNION ALL

### Domain-Specific Queries (Business Intelligence)

```bash
mysql -u ecommerce_user -p ecommerce < sql/04_queries_domain.sql
```

**Sample queries in this file:**
- **Revenue reports** (total, by country, by category)
- **Customer metrics** (Customer Lifetime Value, Average Order Value)
- **Segmentation** (high-value vs low-value customers)
- **Cancellation analysis** (unused payments, refund trends)
- **Partition pruning** (filtering by year to demo partitioning benefit)
- **Retention cohorts** (which cohort spent most)

---

## ⚙️ Configuration Details

### HikariCP Connection Pool (`application.properties`)

```properties
spring.datasource.hikari.pool-name=EcommerceHikariPool
spring.datasource.hikari.maximum-pool-size=10      # Max connections
spring.datasource.hikari.minimum-idle=2            # Min idle connections
spring.datasource.hikari.idle-timeout=30000        # 30 sec before closing idle conn
spring.datasource.hikari.connection-timeout=20000  # 20 sec to acquire connection
spring.datasource.hikari.max-lifetime=1800000      # 30 min max connection lifetime
```

**Why this matters:**
- Prevents resource exhaustion (max 10 concurrent DB connections)
- Maintains minimum pool for quick response (min_idle=2)
- Recycles stale connections (max_lifetime=30min)
- Timeouts prevent hanging requests

### Hibernate/JPA Settings

```properties
spring.jpa.hibernate.ddl-auto=none  # Don't auto-create schema; we use SQL scripts
spring.jpa.show-sql=true             # Log SQL queries (useful for debugging)
spring.jpa.open-in-view=false        # Disable; avoid N+1 query problems
```

---

## 📈 Demonstration Scenarios

### **Scenario 1: Show Database Normalization (3NF)**

1. Open [docs/RELATIONAL_MODEL.md](docs/RELATIONAL_MODEL.md)
2. Explain entity-relationship diagram
3. Show `sql/01_schema.sql` highlighting:
   - Atomic columns (1NF)
   - No partial dependencies (2NF)
   - No transitive dependencies (3NF)
   - Example: `order_items.unit_price` is snapshot of product price, not FK referencing products.price

### **Scenario 2: Docker Orchestration**

1. Show `Dockerfile`:
   ```dockerfile
   FROM maven:3.9 AS build
   RUN mvn clean package              # Stage 1: compile & package
   
   FROM eclipse-temurin:17-jre        # Stage 2: slim runtime
   COPY --from=build /app/target/*.jar app.jar
   ```
   **Why multi-stage?** Reduces final image from 500MB+ (Maven) to ~450MB (JRE only).

2. Show `docker-compose.yml`:
   - MySQL with auto-init SQL scripts
   - Health check (MySQL readiness probe)
   - Service dependency: app waits for MySQL

3. Run:
   ```bash
   docker compose up --build
   docker ps  # Show running containers
   ```

### **Scenario 3: JDBC Transaction Demo**

1. Open [jdbc/OrderJdbcDao.java](src/main/java/com/internship/ecommerce/jdbc/OrderJdbcDao.java)
2. Highlight transaction block:
   ```java
   Connection conn = null;
   try {
       conn = dataSource.getConnection();
       conn.setAutoCommit(false);        // Start transaction
       // Insert order + items
       conn.commit();                     // All-or-nothing
   } catch (SQLException e) {
       conn.rollback();                   // Rollback on error
   }
   ```
3. Demo endpoint:
   ```bash
   curl -X POST http://localhost:8080/api/orders \
     -H "Content-Type: application/json" \
     -d '{"customerId":1,"items":[{"productId":1,"quantity":5}]}'
   ```

### **Scenario 4: SQL Injection Vulnerability**

1. Open [jdbc/StatementVsPreparedStatementDemo.java](src/main/java/com/internship/ecommerce/jdbc/StatementVsPreparedStatementDemo.java)
2. Show unsafe code:
   ```java
   String sql = "SELECT * FROM customers WHERE country = '" + country + "'";
   // Malicious input: ' OR '1'='1'; DROP TABLE orders; --
   // Becomes: SELECT * FROM customers WHERE country = '' OR '1'='1'; DROP TABLE orders; --'
   ```
3. Show safe code:
   ```java
   String sql = "SELECT * FROM customers WHERE country = ?";
   pstmt.setString(1, country);  // Parameter binding
   ```
4. Demo:
   ```bash
   # Unsafe (vulnerable):
   curl "http://localhost:8080/api/jdbc/statement?country=USA' OR '1'='1"
   
   # Safe (immune):
   curl "http://localhost:8080/api/jdbc/prepared?country=USA' OR '1'='1"
   ```

### **Scenario 5: Connection Pool Performance**

1. Show `ConnectionPoolInspector.java` endpoint
2. Call pool stats:
   ```bash
   curl "http://localhost:8080/api/jdbc/pool/stats"
   ```
   Expected output:
   ```json
   {
     "activeConnections": 2,
     "idleConnections": 3,
     "totalConnections": 5,
     "maxPoolSize": 10,
     "minIdle": 2,
     "pendingThreads": 0
   }
   ```
3. Run concurrent requests to exercise the pool:
   ```bash
   curl -X POST "http://localhost:8080/api/jdbc/pool/exercise?iterations=50"
   ```

---

## 🔍 Project Structure

```
ecommerce-order-system/
├── Dockerfile                          # Multi-stage build
├── docker-compose.yml                  # MySQL + app orchestration
├── pom.xml                             # Maven dependencies
├── README.md                           # Quick start guide
├── PRESENTATION_GUIDE.md               # This file
│
├── docs/
│   └── RELATIONAL_MODEL.md             # Schema design & normalization
│
├── sql/
│   ├── 01_schema.sql                   # DDL: tables, indexes, partitions
│   ├── 02_seed.sql                     # DML: sample data (~50 customers, 100+ orders)
│   ├── 03_queries_generic.sql          # SELECT, JOIN, GROUP BY, window functions
│   └── 04_queries_domain.sql           # Business intelligence queries
│
└── src/main/java/com/internship/ecommerce/
    ├── EcommerceApplication.java       # Spring Boot entry point
    ├── config/                         # Spring configuration (if any)
    ├── controller/                     # REST endpoints
    │   ├── CatalogController.java      # Product/customer reads
    │   ├── OrderController.java        # Order CRUD
    │   └── JdbcDemoController.java     # JDBC demos (Statement vs PreparedStatement)
    ├── dto/                             # Data Transfer Objects
    │   ├── PlaceOrderRequest.java      # Request DTO
    │   └── OrderReportRow.java         # Report DTO
    ├── exception/
    │   └── GlobalExceptionHandler.java # Centralized error handling
    ├── jdbc/
    │   ├── OrderJdbcDao.java           # Raw JDBC DAO (demo + integration)
    │   ├── StatementVsPreparedStatementDemo.java
    │   └── ConnectionPoolInspector.java # Pool metrics & exercise
    ├── model/                          # JPA entities
    │   ├── Category, Customer, Product, Order, OrderItem, OrderStatus, Payment
    ├── repository/                     # Spring Data JPA repositories
    │   ├── CustomerRepository.java
    │   ├── OrderRepository.java
    │   ├── OrderItemRepository.java
    │   └── ProductRepository.java
    └── service/
        └── EcommerceService.java       # Business logic layer
```

---

## ✅ Validation Checklist

Before presenting, verify:

- [ ] Docker installed (`docker --version`)
- [ ] Docker Compose installed (`docker compose --version`)
- [ ] Enough disk space for MySQL + app images (~1.5 GB)
- [ ] Port 8080 (app) and 3306 (MySQL) are free
- [ ] Internet connection to download Maven dependencies & base images

**Quick validation:**
```bash
cd /Users/marbaz/Downloads/ecommerce-order-system
docker compose up --build
# Wait for "Started EcommerceApplication"
curl "http://localhost:8080/api/catalog/products"  # Should return JSON
docker compose down
```

---

## 📝 Key Takeaways to Emphasize

1. **Full-Stack Database Proficiency**
   - Design (3NF normalization, ER modeling)
   - Query writing (complex SQL with joins, aggregations, analytic functions)
   - Performance (indexing, partitioning, pool management)

2. **Enterprise Patterns**
   - Layered architecture (Controller → Service → DAO)
   - Transaction management (ACID properties, commit/rollback)
   - Connection pooling (resource optimization under load)

3. **Security & Best Practices**
   - Parameterized queries prevent SQL injection
   - HikariCP prevents connection exhaustion
   - DDL separation ensures reproducible deployments

4. **DevOps & Deployment**
   - Multi-stage Docker build optimizes image size
   - docker-compose demonstrates service orchestration
   - Health checks ensure robust startup

---

## 🆘 Troubleshooting

| Issue | Solution |
|-------|----------|
| `docker: command not found` | Install Docker Desktop (macOS) |
| `Cannot connect to Docker daemon` | Start Docker Desktop; `docker ps` should work |
| `port 8080 already in use` | `lsof -i :8080` to find process; kill or change port |
| `port 3306 already in use` | `lsof -i :3306`; MySQL instance running locally |
| `MySQL health check fails` | Wait 30–60 sec; check `docker logs ecommerce-mysql` |
| `app won't start, connection refused` | Ensure MySQL is healthy first: `docker logs ecommerce-mysql` |
| `No queries executed after curl` | Verify port 8080 is open: `curl http://localhost:8080/health` |
| `SQL file syntax error` | Ensure MySQL 8+; check encoding (UTF-8) |

---

## 🎓 Learning Resources

- **Relational Databases:** [docs/RELATIONAL_MODEL.md](docs/RELATIONAL_MODEL.md)
- **SQL Queries:** [sql/03_queries_generic.sql](sql/03_queries_generic.sql) (read + run line-by-line)
- **JDBC Patterns:** [sql/04_queries_domain.sql](sql/04_queries_domain.sql) (business context)
- **Spring Boot:** [Spring Boot Official Docs](https://spring.io/projects/spring-boot)
- **MySQL Partitioning:** [MySQL Documentation](https://dev.mysql.com/doc/refman/8.0/en/partitioning.html)

---

## 💡 Next Steps (Optional Enhancements)

If presenting to advanced audiences:

1. **Caching**: Add Redis for frequently accessed products
2. **Async Processing**: Use message queues (RabbitMQ) for order processing
3. **Monitoring**: Integrate Prometheus + Grafana for metrics
4. **API Versioning**: Demonstrate v1/v2 endpoint versioning
5. **Load Testing**: Use `apache-ab` or `wrk` to stress test connection pool

---

**Last Updated:** June 2026 | **Project Version:** 1.0.0
