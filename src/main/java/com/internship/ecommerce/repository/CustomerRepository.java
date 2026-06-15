package com.internship.ecommerce.repository;

import com.internship.ecommerce.model.Customer;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface CustomerRepository extends JpaRepository<Customer, Long> {
    List<Customer> findByCountry(String country);
}
