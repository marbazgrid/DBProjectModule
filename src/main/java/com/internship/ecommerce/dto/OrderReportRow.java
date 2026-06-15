package com.internship.ecommerce.dto;

import lombok.AllArgsConstructor;
import lombok.Data;
import java.math.BigDecimal;

@Data
@AllArgsConstructor
public class OrderReportRow {
    private String country;
    private int orders;
    private BigDecimal revenue;
}
