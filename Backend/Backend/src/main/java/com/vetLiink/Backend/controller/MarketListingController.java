package com.vetLiink.Backend.controller;

import com.vetLiink.Backend.dto.ErrorResponse;
import com.vetLiink.Backend.dto.MarketListingDTO;
import com.vetLiink.Backend.service.MarketListingService;
import lombok.AllArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/market-listings")
@CrossOrigin(origins = "*")
@AllArgsConstructor
public class MarketListingController {
    private final MarketListingService marketListingService;

    @GetMapping
    public ResponseEntity<List<MarketListingDTO>> getListings(
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String type,
            @RequestParam(required = false) String q,
            @RequestParam(required = false) Long sellerId
    ) {
        return ResponseEntity.ok(marketListingService.getListings(status, type, q, sellerId));
    }

    @GetMapping("/{id}")
    public ResponseEntity<?> getListingById(@PathVariable Long id) {
        try {
            return ResponseEntity.ok(marketListingService.getListingById(id));
        } catch (Exception e) {
            return ResponseEntity.status(404).body(ErrorResponse.builder().message(e.getMessage()).status(404).build());
        }
    }

    @GetMapping("/seller/{sellerId}")
    public ResponseEntity<List<MarketListingDTO>> getListingsBySeller(@PathVariable Long sellerId) {
        return ResponseEntity.ok(marketListingService.getListingsBySeller(sellerId));
    }

    @PostMapping
    public ResponseEntity<?> createListing(@RequestBody MarketListingDTO request) {
        try {
            return ResponseEntity.status(201).body(marketListingService.createListing(request));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(ErrorResponse.builder().message(e.getMessage()).status(400).build());
        }
    }

    @PutMapping("/{id}")
    public ResponseEntity<?> updateListing(@PathVariable Long id, @RequestBody MarketListingDTO request) {
        try {
            return ResponseEntity.ok(marketListingService.updateListing(id, request));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(ErrorResponse.builder().message(e.getMessage()).status(400).build());
        }
    }

    @PutMapping("/{id}/sold")
    public ResponseEntity<?> markListingAsSold(@PathVariable Long id) {
        try {
            return ResponseEntity.ok(marketListingService.markAsSold(id));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(ErrorResponse.builder().message(e.getMessage()).status(400).build());
        }
    }

    @GetMapping("/seller/{sellerId}/all")
    public ResponseEntity<List<MarketListingDTO>> getAllListingsBySeller(@PathVariable Long sellerId) {
        return ResponseEntity.ok(marketListingService.getMyListings(sellerId));
    }

    @PostMapping("/{id}/purchase")
    public ResponseEntity<?> purchaseListing(
            @PathVariable Long id,
            @RequestBody Map<String, Object> body
    ) {
        try {
            Long buyerId = body.get("buyerId") != null ? Long.valueOf(body.get("buyerId").toString()) : null;
            Integer quantity = body.get("quantity") != null ? Integer.valueOf(body.get("quantity").toString()) : 1;
            return ResponseEntity.ok(marketListingService.purchaseListing(id, buyerId, quantity));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(ErrorResponse.builder().message(e.getMessage()).status(400).build());
        }
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<?> deleteListing(@PathVariable Long id) {
        try {
            marketListingService.deleteListing(id);
            return ResponseEntity.ok(Map.of("message", "Listing deleted successfully"));
        } catch (Exception e) {
            return ResponseEntity.status(404).body(ErrorResponse.builder().message(e.getMessage()).status(404).build());
        }
    }
}
