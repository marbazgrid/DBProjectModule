package com.internship.ecommerce.repository;

import com.internship.ecommerce.model.Product;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import java.util.List;

public interface ProductRepository extends JpaRepository<Product, Long> {

    List<Product> findByCategoryId(Long categoryId);

    // Domain query expressed as JPQL
    @Query("SELECT p FROM Product p WHERE p.stockQty < :threshold ORDER BY p.stockQty ASC")
    List<Product> findLowStock(int threshold);
}
