package com.vetLiink.Backend.service;

import com.vetLiink.Backend.dto.MarketListingDTO;
import com.vetLiink.Backend.entity.MarketListing;
import com.vetLiink.Backend.entity.User;
import com.vetLiink.Backend.repository.MarketListingRepository;
import com.vetLiink.Backend.repository.UserRepository;
import lombok.AllArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Locale;
import java.util.stream.Collectors;

@Service
@AllArgsConstructor
public class MarketListingService {
    private final MarketListingRepository marketListingRepository;
    private final UserRepository userRepository;

    @Transactional(readOnly = true)
    public List<MarketListingDTO> getListings(String status, String type, String query, Long sellerId) {
        MarketListing.ListingStatus listingStatus = parseStatus(status);
        List<MarketListing> listings = marketListingRepository.findByStatus(listingStatus);

        return listings.stream()
                .filter(this::isListingVisible)
                .filter(listing -> hasStock(listing))
                .filter(listing -> sellerId == null || sellerId.equals(listing.getSellerId()))
                .filter(listing -> type == null || type.isBlank() || listing.getType() == parseType(type))
                .filter(listing -> query == null || query.isBlank() || matchesSearch(listing, query))
                .map(this::convertToDTO)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public List<MarketListingDTO> getMyListings(Long sellerId) {
        return marketListingRepository.findAll().stream()
                .filter(listing -> sellerId.equals(listing.getSellerId()))
                .map(this::convertToDTO)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public MarketListingDTO getListingById(Long id) {
        MarketListing listing = marketListingRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Listing not found"));
        return convertToDTO(listing);
    }

    @Transactional(readOnly = true)
    public List<MarketListingDTO> getListingsBySeller(Long sellerId) {
        return getMyListings(sellerId);
    }

    @Transactional
    public MarketListingDTO createListing(MarketListingDTO request) {
        validateRequest(request);

        User seller = userRepository.findById(request.getSellerId())
                .orElseThrow(() -> new RuntimeException("Seller not found"));

        MarketListing listing = new MarketListing();
        applyRequest(listing, request, true);
        listing.setCreatedAt(LocalDateTime.now());
        listing.setStatus(MarketListing.ListingStatus.ACTIVE);
        listing.setSellerId(seller.getId());

        if (listing.getInitialQuantity() == null && listing.getQuantityAvailable() != null) {
            listing.setInitialQuantity(listing.getQuantityAvailable());
        }

        syncTotalPrice(listing);

        if (listing.getLocation() == null || listing.getLocation().isBlank()) {
            listing.setLocation(buildSellerLocation(seller));
        }

        if (listing.getExpiresAt() == null) {
            listing.setExpiresAt(LocalDateTime.now().plusDays(30));
        }

        return convertToDTO(marketListingRepository.save(listing));
    }

    @Transactional
    public MarketListingDTO updateListing(Long id, MarketListingDTO request) {
        MarketListing listing = marketListingRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Listing not found"));

        if (request.getSellerId() != null && !request.getSellerId().equals(listing.getSellerId())) {
            User seller = userRepository.findById(request.getSellerId())
                    .orElseThrow(() -> new RuntimeException("Seller not found"));
            listing.setSellerId(seller.getId());
        }

        applyRequest(listing, request, false);
        syncTotalPrice(listing);

        if (request.getStatus() != null) {
            listing.setStatus(parseStatus(request.getStatus()));
        }
        if (request.getExpiresAt() != null) {
            listing.setExpiresAt(request.getExpiresAt());
        }

        return convertToDTO(marketListingRepository.save(listing));
    }

    @Transactional
    public MarketListingDTO purchaseListing(Long id, Long buyerId, Integer purchaseQuantity) {
        if (purchaseQuantity == null || purchaseQuantity <= 0) {
            throw new RuntimeException("Please enter a valid quantity to buy");
        }

        MarketListing listing = marketListingRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Listing not found"));

        if (listing.getStatus() != MarketListing.ListingStatus.ACTIVE) {
            throw new RuntimeException("This listing is no longer available");
        }

        if (buyerId != null && buyerId.equals(listing.getSellerId())) {
            throw new RuntimeException("You cannot buy your own listing");
        }

        int available = resolveQuantityAvailable(listing);
        if (purchaseQuantity > available) {
            throw new RuntimeException("Only " + available + " unit(s) available");
        }

        int remaining = available - purchaseQuantity;
        listing.setQuantityAvailable(remaining);
        syncTotalPrice(listing);

        if (remaining <= 0) {
            listing.setStatus(MarketListing.ListingStatus.SOLD);
            listing.setQuantityAvailable(0);
            listing.setPrice(BigDecimal.ZERO);
        }

        return convertToDTO(marketListingRepository.save(listing));
    }

    @Transactional
    public MarketListingDTO markAsSold(Long id) {
        MarketListing listing = marketListingRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Listing not found"));
        listing.setStatus(MarketListing.ListingStatus.SOLD);
        listing.setQuantityAvailable(0);
        listing.setPrice(BigDecimal.ZERO);
        return convertToDTO(marketListingRepository.save(listing));
    }

    @Transactional
    public void deleteListing(Long id) {
        if (!marketListingRepository.existsById(id)) {
            throw new RuntimeException("Listing not found");
        }
        marketListingRepository.deleteById(id);
    }

    private void applyRequest(MarketListing listing, MarketListingDTO request, boolean isCreate) {
        if (request.getTitle() != null) {
            listing.setTitle(request.getTitle().trim());
        }
        if (request.getDescription() != null) {
            listing.setDescription(request.getDescription().trim());
        }
        if (request.getUnitPrice() != null) {
            listing.setUnitPrice(request.getUnitPrice());
        } else if (isCreate && request.getPrice() != null && request.getQuantityAvailable() != null) {
            listing.setUnitPrice(request.getPrice());
        }
        if (request.getQuantityAvailable() != null) {
            listing.setQuantityAvailable(request.getQuantityAvailable());
            if (isCreate || listing.getInitialQuantity() == null) {
                listing.setInitialQuantity(request.getQuantityAvailable());
            }
        }
        if (request.getLocation() != null) {
            String location = request.getLocation().trim();
            listing.setLocation(location.isEmpty() ? null : location);
        }
        if (request.getType() != null) {
            listing.setType(parseType(request.getType()));
        }
        if (request.getImageUrl() != null) {
            String imageUrl = request.getImageUrl().trim();
            listing.setImageUrl(imageUrl.isEmpty() ? null : imageUrl);
        }
        if (request.getExpiresAt() != null) {
            listing.setExpiresAt(request.getExpiresAt());
        }
    }

    private void syncTotalPrice(MarketListing listing) {
        if (listing.getUnitPrice() != null && listing.getQuantityAvailable() != null) {
            listing.setPrice(listing.getUnitPrice().multiply(BigDecimal.valueOf(listing.getQuantityAvailable())));
        } else if (listing.getUnitPrice() != null) {
            listing.setPrice(listing.getUnitPrice());
        }
    }

    private void validateRequest(MarketListingDTO request) {
        if (request.getTitle() == null || request.getTitle().trim().isEmpty()) {
            throw new RuntimeException("Please enter a title for your listing");
        }
        BigDecimal unitPrice = request.getUnitPrice() != null ? request.getUnitPrice() : request.getPrice();
        if (unitPrice == null || unitPrice.compareTo(BigDecimal.ZERO) <= 0) {
            throw new RuntimeException("Unit price must be greater than zero");
        }
        if (request.getQuantityAvailable() == null || request.getQuantityAvailable() <= 0) {
            throw new RuntimeException("Quantity must be at least 1");
        }
        if (request.getSellerId() == null) {
            throw new RuntimeException("You must be signed in to create a listing");
        }
        if (request.getType() == null || request.getType().isBlank()) {
            throw new RuntimeException("Please choose a category");
        }
        if (request.getDescription() == null || request.getDescription().trim().isEmpty()) {
            throw new RuntimeException("Please add a description so buyers know what you are selling");
        }
    }

    private boolean hasStock(MarketListing listing) {
        if (listing.getStatus() != MarketListing.ListingStatus.ACTIVE) {
            return true;
        }
        return resolveQuantityAvailable(listing) > 0;
    }

    private int resolveQuantityAvailable(MarketListing listing) {
        if (listing.getQuantityAvailable() != null) {
            return listing.getQuantityAvailable();
        }
        if (listing.getQuantity() != null && !listing.getQuantity().isBlank()) {
            try {
                String digits = listing.getQuantity().replaceAll("[^0-9]", "");
                if (!digits.isEmpty()) {
                    return Integer.parseInt(digits);
                }
            } catch (NumberFormatException ignored) {
            }
        }
        return listing.getPrice() != null ? 1 : 0;
    }

    private BigDecimal resolveUnitPrice(MarketListing listing) {
        if (listing.getUnitPrice() != null) {
            return listing.getUnitPrice();
        }
        if (listing.getPrice() != null) {
            int qty = Math.max(resolveQuantityAvailable(listing), 1);
            return listing.getPrice().divide(BigDecimal.valueOf(qty), 2, java.math.RoundingMode.HALF_UP);
        }
        return BigDecimal.ZERO;
    }

    private boolean isListingVisible(MarketListing listing) {
        if (listing.getStatus() != MarketListing.ListingStatus.ACTIVE) {
            return true;
        }
        return listing.getExpiresAt() == null || listing.getExpiresAt().isAfter(LocalDateTime.now());
    }

    private String buildSellerLocation(User seller) {
        if (seller.getSector() != null && seller.getDistrict() != null) {
            return seller.getSector() + ", " + seller.getDistrict();
        }
        if (seller.getSector() != null) {
            return seller.getSector();
        }
        if (seller.getDistrict() != null) {
            return seller.getDistrict();
        }
        return null;
    }

    private boolean matchesSearch(MarketListing listing, String query) {
        String needle = query.toLowerCase(Locale.ROOT).trim();
        User seller = listing.getSellerId() != null
                ? userRepository.findById(listing.getSellerId()).orElse(null)
                : null;

        return safeLower(listing.getTitle()).contains(needle)
                || safeLower(listing.getDescription()).contains(needle)
                || safeLower(listing.getLocation()).contains(needle)
                || (seller != null && safeLower(seller.getName()).contains(needle))
                || (seller != null && safeLower(seller.getDistrict()).contains(needle))
                || (seller != null && safeLower(seller.getSector()).contains(needle));
    }

    private String safeLower(String value) {
        return value == null ? "" : value.toLowerCase(Locale.ROOT);
    }

    private MarketListing.ListingType parseType(String value) {
        try {
            return MarketListing.ListingType.valueOf(value.trim().toUpperCase(Locale.ROOT));
        } catch (Exception e) {
            throw new RuntimeException("Invalid listing category: " + value);
        }
    }

    private MarketListing.ListingStatus parseStatus(String value) {
        if (value == null || value.isBlank()) {
            return MarketListing.ListingStatus.ACTIVE;
        }

        try {
            return MarketListing.ListingStatus.valueOf(value.trim().toUpperCase(Locale.ROOT));
        } catch (Exception e) {
            throw new RuntimeException("Invalid listing status: " + value);
        }
    }

    private MarketListingDTO convertToDTO(MarketListing listing) {
        String sellerName = null;
        String sellerEmail = null;
        String sellerPhone = null;
        String sellerDistrict = null;
        String sellerSector = null;

        if (listing.getSellerId() != null) {
            User seller = userRepository.findById(listing.getSellerId()).orElse(null);
            if (seller != null) {
                sellerName = seller.getName();
                sellerEmail = seller.getEmail();
                sellerPhone = seller.getPhoneNumber();
                sellerDistrict = seller.getDistrict();
                sellerSector = seller.getSector();
            }
        }

        BigDecimal unitPrice = resolveUnitPrice(listing);
        int quantityAvailable = resolveQuantityAvailable(listing);
        BigDecimal totalPrice = unitPrice.multiply(BigDecimal.valueOf(Math.max(quantityAvailable, 0)));

        return MarketListingDTO.builder()
                .id(listing.getId())
                .title(listing.getTitle())
                .description(listing.getDescription())
                .price(totalPrice)
                .unitPrice(unitPrice)
                .quantityAvailable(quantityAvailable)
                .initialQuantity(listing.getInitialQuantity() != null ? listing.getInitialQuantity() : quantityAvailable)
                .location(listing.getLocation())
                .type(listing.getType() != null ? listing.getType().name() : null)
                .status(listing.getStatus() != null ? listing.getStatus().name() : null)
                .imageUrl(listing.getImageUrl())
                .sellerId(listing.getSellerId())
                .sellerName(sellerName)
                .sellerEmail(sellerEmail)
                .sellerPhone(sellerPhone)
                .sellerDistrict(sellerDistrict)
                .sellerSector(sellerSector)
                .createdAt(listing.getCreatedAt())
                .expiresAt(listing.getExpiresAt())
                .build();
    }
}
