# E-Commerce Order Management System
### Java Internship — Databases Capstone (Spring Boot + MySQL)

A single project that demonstrates **every** task in the **Databases** section of
the internship: Docker, Relational Model Design, SQL querying (generic + domain),
JDBC (Statement vs PreparedStatement, capstone integration, connection pooling),
RDBMS concepts, and DB-engineering fundamentals (indexing & partitioning).

---

## Module → Where it's demonstrated

| Internship task | Where in this project |
|-----------------|-----------------------|
| **Docker** | `Dockerfile` (multi-stage build) + `docker-compose.yml` (MySQL + app, auto-loaded SQL). |
| **Relational Model Design** | `docs/RELATIONAL_MODEL.md` + `sql/01_schema.sql` (entities, FKs, normalization to 3NF). |
| **Querying Data with SQL — generic task** | `sql/03_queries_generic.sql` (SELECT/JOIN/GROUP BY/subqueries/window functions/UNION). |
| **Querying Data with SQL — domain task** | `sql/04_queries_domain.sql` (revenue reports, CLV, AOV, cancellation rate, partition pruning). |
| **JDBC — Statement vs PreparedStatement** | `jdbc/StatementVsPreparedStatementDemo.java` + `/api/jdbc/statement` & `/api/jdbc/prepared`. |
| **JDBC — Adding JDBC to capstone** | `jdbc/OrderJdbcDao.java` (raw JDBC DAO, transactions) wired into the REST API. |
| **JDBC — Connection Pooling** | HikariCP config in `application.properties` + `jdbc/ConnectionPoolInspector.java` + `/api/jdbc/pool/*`. |
| **RDBMS (Relational DBMS)** | MySQL/InnoDB engine, ACID transactions, views (`v_order_summary`), constraints. |
| **DB Engineering Fundamentals — Indexing** | Single & composite indexes in `sql/01_schema.sql`. |
| **DB Engineering Fundamentals — Partitioning** | `orders` table `PARTITION BY RANGE (YEAR(order_date))` + pruning demo query D11. |

---

## Tech stack

- Java 17, Spring Boot 3.2 (Web, Data JPA, JDBC, Validation)
- MySQL 8 (InnoDB), HikariCP connection pool
- Maven, Docker / docker-compose, Lombok

---

## How to run

### Option A — Everything in Docker (recommended for the mentor)

```bash
docker compose up --build
```

This starts MySQL (auto-loading `sql/01_schema.sql` and `sql/02_seed.sql`),
builds the app image, waits until MySQL is healthy, then starts the API on
`http://localhost:8080`.

### Option B — Run locally against your own MySQL

1. Create the DB and load data:
   ```bash
   mysql -u root -p < sql/01_schema.sql
   mysql -u root -p < sql/02_seed.sql
   ```
2. Adjust credentials in `src/main/resources/application.properties` (or set
   `DB_HOST`, `DB_USER`, `DB_PASSWORD` env vars).
3. Start the app:
   ```bash
   mvn spring-boot:run
   ```

---

## Try the endpoints

```bash
# JPA reads
curl "http://localhost:8080/api/catalog/products"
curl "http://localhost:8080/api/catalog/products/low-stock?threshold=50"
curl "http://localhost:8080/api/catalog/customers?country=India"

# Raw-JDBC write (place an order inside a transaction)
curl -X POST http://localhost:8080/api/orders \
  -H "Content-Type: application/json" \
  -d '{"customerId":1,"items":[{"productId":1,"quantity":1},{"productId":2,"quantity":2}]}'

# Raw-JDBC report (multi-table JOIN)
curl "http://localhost:8080/api/orders/reports/revenue-by-country"

# JDBC demos
curl "http://localhost:8080/api/jdbc/statement?country=USA"     # concatenated SQL (unsafe demo)
curl "http://localhost:8080/api/jdbc/prepared?country=USA"      # parameterized (safe)
curl -X POST "http://localhost:8080/api/jdbc/benchmark?rows=1000"

# Connection pool metrics
curl "http://localhost:8080/api/jdbc/pool/stats"
curl -X POST "http://localhost:8080/api/jdbc/pool/exercise?iterations=50"
```

---

## Running the SQL task files manually

The two query files are meant to be run statement-by-statement so you can show
results to your mentor:

```bash
mysql -u ecommerce_user -p ecommerce < sql/03_queries_generic.sql
mysql -u ecommerce_user -p ecommerce < sql/04_queries_domain.sql
```

Query **D11** uses `EXPLAIN` to show **partition pruning** — only the `p2025`
partition is scanned for a 2025 date range.

---

## Project layout

```
ecommerce-order-system/
├── Dockerfile                 # Docker task: multi-stage build
├── docker-compose.yml         # Docker task: MySQL + app orchestration
├── pom.xml
├── docs/
│   └── RELATIONAL_MODEL.md    # Relational Model Design task
├── sql/
│   ├── 01_schema.sql          # DDL: design + indexes + partitioning
│   ├── 02_seed.sql            # sample data
│   ├── 03_queries_generic.sql # SQL generic task
│   └── 04_queries_domain.sql  # SQL domain task
└── src/main/java/com/internship/ecommerce/
    ├── config/  controller/  dto/  exception/
    ├── jdbc/                  # JDBC tasks (Statement vs Prepared, DAO, pooling)
    ├── model/  repository/  service/
    └── EcommerceApplication.java
```
