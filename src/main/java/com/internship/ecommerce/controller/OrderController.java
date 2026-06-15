package com.internship.ecommerce.controller;

import com.internship.ecommerce.dto.OrderReportRow;
import com.internship.ecommerce.dto.PlaceOrderRequest;
import com.internship.ecommerce.service.EcommerceService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/** Raw-JDBC backed write + report endpoints. */
@RestController
@RequestMapping("/api/orders")
@RequiredArgsConstructor
public class OrderController {

    private final EcommerceService service;

    @PostMapping
    public Map<String, Object> placeOrder(@Valid @RequestBody PlaceOrderRequest request) {
        Long id = service.placeOrder(request);
        return Map.of("orderId", id, "status", "PENDING");
    }

    @GetMapping("/reports/revenue-by-country")
    public List<OrderReportRow> revenueByCountry() {
        return service.revenueByCountry();
    }
}
