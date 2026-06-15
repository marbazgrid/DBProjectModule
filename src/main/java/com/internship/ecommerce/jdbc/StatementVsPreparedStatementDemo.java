package com.internship.ecommerce.jdbc;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

import javax.sql.DataSource;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;

/**
 * JDBC TASK: "Statement vs Prepared Statement".
 *
 * This class demonstrates BOTH approaches against the same table and explains
 * the difference in security (SQL injection) and performance (pre-compilation /
 * plan caching). It uses raw JDBC obtained from the pooled DataSource.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class StatementVsPreparedStatementDemo {

    private final DataSource dataSource;

    /**
     * VULNERABLE / DISCOURAGED: java.sql.Statement with string concatenation.
     * If userInput were "USA' OR '1'='1", the WHERE clause would be bypassed.
     * Provided ONLY to illustrate why this is wrong.
     */
    public List<String> findCustomersByCountry_Statement(String country) {
        List<String> names = new ArrayList<>();
        String sql = "SELECT first_name, last_name FROM customers " +
                     "WHERE country = '" + country + "'"; // <-- injection risk!
        log.warn("[Statement] Executing concatenated SQL: {}", sql);

        try (Connection conn = dataSource.getConnection();
             Statement stmt = conn.createStatement();
             ResultSet rs = stmt.executeQuery(sql)) {
            while (rs.next()) {
                names.add(rs.getString("first_name") + " " + rs.getString("last_name"));
            }
        } catch (SQLException e) {
            throw new RuntimeException("Statement query failed", e);
        }
        return names;
    }

    /**
     * RECOMMENDED: java.sql.PreparedStatement with bind parameters.
     * Input is sent separately from the SQL text, so injection is impossible
     * and the database can cache the compiled execution plan.
     */
    public List<String> findCustomersByCountry_Prepared(String country) {
        List<String> names = new ArrayList<>();
        String sql = "SELECT first_name, last_name FROM customers WHERE country = ?";
        log.info("[PreparedStatement] Executing parameterized SQL with bind value: {}", country);

        try (Connection conn = dataSource.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, country);           // safe bind
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    names.add(rs.getString("first_name") + " " + rs.getString("last_name"));
                }
            }
        } catch (SQLException e) {
            throw new RuntimeException("PreparedStatement query failed", e);
        }
        return names;
    }

    /**
     * Performance illustration: insert N rows using a reused PreparedStatement
     * with batching, versus what a naive Statement-per-row loop would do.
     * Returns elapsed milliseconds for the prepared/batched approach.
     */
    public long benchmarkBatchInsert(int rows) {
        String sql = "INSERT INTO reviews (product_id, customer_id, rating, comment) " +
                     "VALUES (?, ?, ?, ?) " +
                     "ON DUPLICATE KEY UPDATE comment = VALUES(comment)";
        long start = System.currentTimeMillis();
        try (Connection conn = dataSource.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            conn.setAutoCommit(false);
            for (int i = 0; i < rows; i++) {
                ps.setLong(1, 1 + (i % 7));        // product_id 1..7
                ps.setLong(2, 1 + (i % 6));        // customer_id 1..6
                ps.setInt(3, 1 + (i % 5));         // rating 1..5
                ps.setString(4, "auto-generated review #" + i);
                ps.addBatch();
            }
            ps.executeBatch();
            conn.commit();
        } catch (SQLException e) {
            throw new RuntimeException("Batch insert failed", e);
        }
        long elapsed = System.currentTimeMillis() - start;
        log.info("[PreparedStatement][batch] Inserted/updated {} rows in {} ms", rows, elapsed);
        return elapsed;
    }
}
