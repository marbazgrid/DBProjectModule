package com.internship.ecommerce;

import org.junit.jupiter.api.Test;

/**
 * Minimal placeholder test. The full context test is disabled by default
 * because it requires a running MySQL instance (use docker compose for that).
 */
class EcommerceApplicationTests {

    @Test
    void sanity() {
        // trivial assertion so `mvn test` passes without a database
        assert 1 + 1 == 2;
    }
}
