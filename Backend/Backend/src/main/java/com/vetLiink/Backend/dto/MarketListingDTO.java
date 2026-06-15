package com.vetLiink.Backend.dto;

import java.math.BigDecimal;
import java.time.LocalDateTime;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class MarketListingDTO {
    private Long id;
    private String title;
    private String description;
    /** Total value = unitPrice × quantityAvailable */
    private BigDecimal price;
    private BigDecimal unitPrice;
    private Integer quantityAvailable;
    private Integer initialQuantity;
    private String location;
    private String type;
    private String status;
    private String imageUrl;
    private Long sellerId;
    private String sellerName;
    private String sellerEmail;
    private String sellerPhone;
    private String sellerDistrict;
    private String sellerSector;
    private LocalDateTime createdAt;
    private LocalDateTime expiresAt;
}
