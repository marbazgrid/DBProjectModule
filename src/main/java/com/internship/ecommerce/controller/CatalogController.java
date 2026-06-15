package com.internship.ecommerce.controller;

import com.internship.ecommerce.model.Customer;
import com.internship.ecommerce.model.Product;
import com.internship.ecommerce.repository.CustomerRepository;
import com.internship.ecommerce.repository.ProductRepository;
import com.internship.ecommerce.service.EcommerceService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

/** JPA-backed read endpoints (Spring Data). */
@RestController
@RequestMapping("/api/catalog")
@RequiredArgsConstructor
public class CatalogController {

    private final ProductRepository productRepository;
    private final CustomerRepository customerRepository;
    private final EcommerceService service;

    @GetMapping("/products")
    public List<Product> products() {
        return productRepository.findAll();
    }

    @GetMapping("/products/low-stock")
    public List<Product> lowStock(@RequestParam(defaultValue = "50") int threshold) {
        return service.lowStockProducts(threshold);
    }

    @GetMapping("/customers")
    public List<Customer> customers(@RequestParam(required = false) String country) {
        return (country == null)
                ? customerRepository.findAll()
                : customerRepository.findByCountry(country);
    }
}
