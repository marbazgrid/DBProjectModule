# Quick Start Cheat Sheet

## 🚀 Run Everything in 1 Command

```bash
cd /Users/marbaz/Downloads/ecommerce-order-system
docker compose up --build
```

**Output:** API at `http://localhost:8080` in ~30 seconds

---

## 🔌 Essential API Calls (Copy-Paste Ready)

### Get Products
```bash
curl "http://localhost:8080/api/catalog/products"
```

### Place an Order
```bash
curl -X POST http://localhost:8080/api/orders \
  -H "Content-Type: application/json" \
  -d '{"customerId":1,"items":[{"productId":1,"quantity":2}]}'
```

### SQL Injection Demo (Safe vs Unsafe)
```bash
# ❌ Vulnerable
curl "http://localhost:8080/api/jdbc/statement?country=USA"

# ✅ Safe
curl "http://localhost:8080/api/jdbc/prepared?country=USA"
```

### Connection Pool Stats
```bash
curl "http://localhost:8080/api/jdbc/pool/stats"
```

---

## 📊 Run SQL Queries Manually

```bash
# Generic queries (JOINs, GROUP BY, window functions)
mysql -u ecommerce_user -p ecommerce < sql/03_queries_generic.sql

# Business intelligence queries (revenue, CLV, segmentation)
mysql -u ecommerce_user -p ecommerce < sql/04_queries_domain.sql
```

---

## 🧹 Cleanup

```bash
# Stop containers, keep data
docker compose down

# Full reset (delete all data)
docker compose down -v
```

---

## 📍 Key Files to Show

| File | Purpose |
|------|---------|
| [docs/RELATIONAL_MODEL.md](docs/RELATIONAL_MODEL.md) | Database design & normalization |
| [sql/01_schema.sql](sql/01_schema.sql) | Schema definition + indexes + partitions |
| [sql/03_queries_generic.sql](sql/03_queries_generic.sql) | SQL fundamentals (SELECT, JOIN, GROUP BY) |
| [sql/04_queries_domain.sql](sql/04_queries_domain.sql) | Business queries (reports, segmentation) |
| [src/main/java/com/internship/ecommerce/jdbc/OrderJdbcDao.java](src/main/java/com/internship/ecommerce/jdbc/OrderJdbcDao.java) | JDBC transaction example |
| [Dockerfile](Dockerfile) | Multi-stage Docker build |
| [docker-compose.yml](docker-compose.yml) | Service orchestration |

---

## ⚡ Performance Facts to Mention

- **Connection Pool:** HikariCP (max 10 concurrent connections, 30-sec idle timeout)
- **Indexing:** Single & composite indexes on high-query columns (product/customer lookups)
- **Partitioning:** Orders table partitioned by year → faster date-range queries
- **Lazy Loading:** O(n+1) avoided via explicit JPA queries in service layer

---

## 🎯 What This Project Proves

✅ Full database design & normalization (3NF)
✅ Complex SQL (JOINs, aggregates, analytic functions, partitioning)
✅ JDBC expertise (transactions, parameterized queries, connection pooling)
✅ REST API design with proper layering
✅ Docker containerization & orchestration
✅ Security best practices (SQL injection prevention)
✅ Performance optimization (caching, indexing, pool tuning)
