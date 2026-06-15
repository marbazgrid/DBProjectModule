# Relational Model Design

This document describes the logical relational model for the E-Commerce Order
Management System and the normalization decisions behind it.

## Entities and Relationships

```
 categories ──┐ (parent_id self-FK, 1:N hierarchy)
      │ 1      │
      │        ▼
      │ N   categories
      ▼
  products ──────< order_items >────── orders ──────< payments
      │ 1                N      N         │ 1   N       (1:N)
      │                                   │
      │ 1                                 │ N
      ▼                                   ▼
   reviews >───────────────────────── customers
        N                  1
```

### Tables

| Table        | Purpose                                   | Key relationships |
|--------------|-------------------------------------------|-------------------|
| categories   | Product categories, self-referencing tree | parent_id → categories.id |
| customers    | People who place orders                   | — |
| products     | Items for sale                            | category_id → categories.id |
| orders       | Order header (one per checkout)           | customer_id → customers.id |
| order_items  | Line items (junction orders↔products)     | order_id → orders, product_id → products |
| payments     | Payment record for an order               | order_id → orders |
| reviews      | Customer rating of a product              | product_id, customer_id |

## Cardinalities

- A **customer** places **many orders** (1:N).
- An **order** contains **many order_items**; a **product** appears in many
  order_items → orders↔products is **many-to-many**, resolved by `order_items`.
- An **order** has **0..1 payment** (modeled as 1:N for partial/retry support).
- A **product** belongs to **one category**; a category can have a **parent**
  category (1:N self-reference → hierarchy).
- A **customer** can review a **product** once (unique constraint on
  product_id + customer_id).

## Normalization (up to 3NF)

- **1NF** – all columns atomic; repeating groups (the items of an order) are
  moved to their own `order_items` table.
- **2NF** – no partial dependency. In `order_items`, `unit_price` depends on the
  full row (the product price *at time of sale*), not on product alone, so it is
  stored as a snapshot rather than always joining to `products`.
- **3NF** – no transitive dependency. Customer attributes live only in
  `customers`; `orders` references them by FK instead of duplicating name/email.

## Integrity Constraints

- Primary keys on every table.
- Foreign keys enforce referential integrity (with `ON DELETE SET NULL` where a
  child can outlive its parent, e.g. product keeps existing if category removed).
- `CHECK` constraints: non-negative price/stock, rating between 1 and 5,
  quantity > 0.
- `UNIQUE` constraints: customer email, category name, one review per
  customer/product.

See `sql/01_schema.sql` for the exact DDL.
