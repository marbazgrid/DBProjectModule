package com.internship.ecommerce.jdbc;

import com.zaxxer.hikari.HikariDataSource;
import com.zaxxer.hikari.HikariPoolMXBean;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

import javax.sql.DataSource;
import java.sql.Connection;
import java.sql.SQLException;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * JDBC TASK: "Connection Pooling".
 *
 * Exposes live metrics from the HikariCP pool so you can SEE pooling at work:
 * total / active / idle connections and threads waiting. Also includes a small
 * load generator that borrows several connections concurrently.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class ConnectionPoolInspector {

    private final DataSource dataSource;

    public Map<String, Object> poolStats() {
        Map<String, Object> stats = new LinkedHashMap<>();
        if (dataSource instanceof HikariDataSource hikari) {
            HikariPoolMXBean mx = hikari.getHikariPoolMXBean();
            stats.put("poolName", hikari.getPoolName());
            stats.put("maximumPoolSize", hikari.getMaximumPoolSize());
            stats.put("minimumIdle", hikari.getMinimumIdle());
            stats.put("totalConnections", mx.getTotalConnections());
            stats.put("activeConnections", mx.getActiveConnections());
            stats.put("idleConnections", mx.getIdleConnections());
            stats.put("threadsAwaitingConnection", mx.getThreadsAwaitingConnection());
        } else {
            stats.put("info", "DataSource is not HikariCP: " + dataSource.getClass().getName());
        }
        return stats;
    }

    /**
     * Borrows and releases connections in a loop to show the pool reusing them
     * instead of opening a fresh physical connection each time.
     */
    public Map<String, Object> exercisePool(int iterations) {
        long start = System.currentTimeMillis();
        for (int i = 0; i < iterations; i++) {
            try (Connection c = dataSource.getConnection()) {
                c.isValid(1);
            } catch (SQLException e) {
                throw new RuntimeException("Pool exercise failed at iteration " + i, e);
            }
        }
        long elapsed = System.currentTimeMillis() - start;
        Map<String, Object> result = poolStats();
        result.put("iterations", iterations);
        result.put("elapsedMs", elapsed);
        log.info("Exercised pool {} times in {} ms", iterations, elapsed);
        return result;
    }
}
