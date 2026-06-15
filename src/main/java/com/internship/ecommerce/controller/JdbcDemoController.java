package com.internship.ecommerce.controller;

import com.internship.ecommerce.jdbc.ConnectionPoolInspector;
import com.internship.ecommerce.jdbc.StatementVsPreparedStatementDemo;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * Endpoints that expose the JDBC submodule demos so a mentor can trigger and
 * observe each one: Statement vs PreparedStatement, batching, and pooling.
 */
@RestController
@RequestMapping("/api/jdbc")
@RequiredArgsConstructor
public class JdbcDemoController {

    private final StatementVsPreparedStatementDemo stmtDemo;
    private final ConnectionPoolInspector poolInspector;

    @GetMapping("/statement")
    public List<String> viaStatement(@RequestParam String country) {
        return stmtDemo.findCustomersByCountry_Statement(country);
    }

    @GetMapping("/prepared")
    public List<String> viaPrepared(@RequestParam String country) {
        return stmtDemo.findCustomersByCountry_Prepared(country);
    }

    @PostMapping("/benchmark")
    public Map<String, Object> benchmark(@RequestParam(defaultValue = "1000") int rows) {
        long ms = stmtDemo.benchmarkBatchInsert(rows);
        return Map.of("rows", rows, "elapsedMs", ms);
    }

    @GetMapping("/pool/stats")
    public Map<String, Object> poolStats() {
        return poolInspector.poolStats();
    }

    @PostMapping("/pool/exercise")
    public Map<String, Object> exercise(@RequestParam(defaultValue = "50") int iterations) {
        return poolInspector.exercisePool(iterations);
    }
}
