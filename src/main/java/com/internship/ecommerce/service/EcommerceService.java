package com.internship.ecommerce.service;

import com.internship.ecommerce.dto.OrderReportRow;
import com.internship.ecommerce.dto.PlaceOrderRequest;
import com.internship.ecommerce.jdbc.OrderJdbcDao;
import com.internship.ecommerce.model.Product;
import com.internship.ecommerce.repository.ProductRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.List;

@Service
@RequiredArgsConstructor
public class EcommerceService {

    private final ProductRepository productRepository;
    private final OrderJdbcDao orderJdbcDao;

    public List<Product> lowStockProducts(int threshold) {
        return productRepository.findLowStock(threshold);
    }

    public Long placeOrder(PlaceOrderRequest request) {
        List<long[]> items = request.getItems().stream()
                .map(l -> new long[]{l.getProductId(), l.getQuantity()})
                .toList();
        return orderJdbcDao.placeOrder(request.getCustomerId(), items);
    }

    public List<OrderReportRow> revenueByCountry() {
        return orderJdbcDao.revenueByCountry();
    }
}
