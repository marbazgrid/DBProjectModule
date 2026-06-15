package com.internship.ecommerce.jdbc;

import com.internship.ecommerce.dto.OrderReportRow;
import com.internship.ecommerce.model.OrderStatus;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Repository;

import javax.sql.DataSource;
import java.math.BigDecimal;
import java.sql.*;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

/**
 * JDBC TASK: "Adding JDBC to the capstone project".
 *
 * A hand-written DAO that uses raw JDBC (PreparedStatement, ResultSet,
 * transaction management) on top of the pooled DataSource. This sits alongside
 * the Spring Data JPA repositories to demonstrate plain-JDBC data access.
 */
@Slf4j
@Repository
@RequiredArgsConstructor
public class OrderJdbcDao {

    private final DataSource dataSource;

    /**
     * Creates an order AND its line items inside a single transaction,
     * recalculating the order total from the items. Demonstrates manual
     * transaction control (commit / rollback) over multiple statements.
     */
    public Long placeOrder(Long customerId, List<long[]> items) {
        // items: each element is {productId, quantity}
        String insertOrder =
                "INSERT INTO orders (customer_id, order_date, status, total_amount) " +
                "VALUES (?, ?, ?, ?)";
        String fetchPrice = "SELECT price FROM products WHERE id = ?";
        String insertItem =
                "INSERT INTO order_items (order_id, product_id, quantity, unit_price) " +
                "VALUES (?, ?, ?, ?)";
        String updateTotal = "UPDATE orders SET total_amount = ? WHERE id = ? AND order_date = ?";

        Connection conn = null;
        try {
            conn = dataSource.getConnection();
            conn.setAutoCommit(false);   // begin transaction

            LocalDate today = LocalDate.now();

            // 1. Insert order header (total filled in later)
            long orderId;
            try (PreparedStatement ps = conn.prepareStatement(
                    insertOrder, Statement.RETURN_GENERATED_KEYS)) {
                ps.setLong(1, customerId);
                ps.setDate(2, Date.valueOf(today));
                ps.setString(3, OrderStatus.PENDING.name());
                ps.setBigDecimal(4, BigDecimal.ZERO);
                ps.executeUpdate();
                try (ResultSet keys = ps.getGeneratedKeys()) {
                    keys.next();
                    orderId = keys.getLong(1);
                }
            }

            // 2. Insert each item, look up the unit price, accumulate total
            BigDecimal total = BigDecimal.ZERO;
            for (long[] item : items) {
                long productId = item[0];
                int qty = (int) item[1];

                BigDecimal price;
                try (PreparedStatement ps = conn.prepareStatement(fetchPrice)) {
                    ps.setLong(1, productId);
                    try (ResultSet rs = ps.executeQuery()) {
                        if (!rs.next()) {
                            throw new SQLException("Product not found: " + productId);
                        }
                        price = rs.getBigDecimal("price");
                    }
                }

                try (PreparedStatement ps = conn.prepareStatement(insertItem)) {
                    ps.setLong(1, orderId);
                    ps.setLong(2, productId);
                    ps.setInt(3, qty);
                    ps.setBigDecimal(4, price);
                    ps.executeUpdate();
                }
                total = total.add(price.multiply(BigDecimal.valueOf(qty)));
            }

            // 3. Update the order total
            try (PreparedStatement ps = conn.prepareStatement(updateTotal)) {
                ps.setBigDecimal(1, total);
                ps.setLong(2, orderId);
                ps.setDate(3, Date.valueOf(today));
                ps.executeUpdate();
            }

            conn.commit();   // all-or-nothing
            log.info("Placed order {} for customer {} total {}", orderId, customerId, total);
            return orderId;

        } catch (SQLException e) {
            rollbackQuietly(conn);
            throw new RuntimeException("placeOrder failed, rolled back", e);
        } finally {
            closeQuietly(conn);
        }
    }

    /**
     * Domain report assembled with a multi-table JOIN via raw JDBC.
     */
    public List<OrderReportRow> revenueByCountry() {
        String sql =
                "SELECT c.country, COUNT(DISTINCT o.id) AS orders, " +
                "       COALESCE(SUM(o.total_amount),0) AS revenue " +
                "FROM customers c " +
                "JOIN orders o ON o.customer_id = c.id " +
                "WHERE o.status <> 'CANCELLED' " +
                "GROUP BY c.country " +
                "ORDER BY revenue DESC";

        List<OrderReportRow> rows = new ArrayList<>();
        try (Connection conn = dataSource.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                rows.add(new OrderReportRow(
                        rs.getString("country"),
                        rs.getInt("orders"),
                        rs.getBigDecimal("revenue")));
            }
        } catch (SQLException e) {
            throw new RuntimeException("revenueByCountry failed", e);
        }
        return rows;
    }

    private void rollbackQuietly(Connection conn) {
        if (conn != null) {
            try { conn.rollback(); } catch (SQLException ignore) {}
        }
    }

    private void closeQuietly(Connection conn) {
        if (conn != null) {
            try { conn.setAutoCommit(true); conn.close(); } catch (SQLException ignore) {}
        }
    }
}
