package com.internship.ecommerce.dto;

import jakarta.validation.constraints.NotNull;
import lombok.Data;
import java.util.List;

@Data
public class PlaceOrderRequest {
    @NotNull
    private Long customerId;

    /** Each line: {productId, quantity}. */
    @NotNull
    private List<Line> items;

    @Data
    public static class Line {
        @NotNull private Long productId;
        @NotNull private Integer quantity;
    }
}
