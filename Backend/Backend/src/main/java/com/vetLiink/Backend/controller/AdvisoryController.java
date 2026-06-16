package com.vetLiink.Backend.controller;

import com.vetLiink.Backend.dto.AdvisoryDTO;
import com.vetLiink.Backend.dto.ErrorResponse;
import com.vetLiink.Backend.service.AdvisoryService;
import lombok.AllArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/advisories")
@CrossOrigin(origins = "*")
@AllArgsConstructor
public class AdvisoryController {

    private final AdvisoryService advisoryService;

    @GetMapping
    public ResponseEntity<List<AdvisoryDTO>> getAdvisories(
            @RequestParam(required = false) String category
    ) {
        return ResponseEntity.ok(advisoryService.getAdvisories(category));
    }

    @GetMapping("/{id}")
    public ResponseEntity<?> getAdvisory(@PathVariable Long id) {
        try {
            return ResponseEntity.ok(advisoryService.getById(id));
        } catch (Exception e) {
            return ResponseEntity.status(404)
                    .body(ErrorResponse.builder().message(e.getMessage()).status(404).build());
        }
    }

    @PostMapping
    public ResponseEntity<?> createAdvisory(@RequestBody AdvisoryDTO dto) {
        try {
            return ResponseEntity.status(201).body(advisoryService.create(dto));
        } catch (Exception e) {
            return ResponseEntity.badRequest()
                    .body(ErrorResponse.builder().message(e.getMessage()).status(400).build());
        }
    }

    @PutMapping("/{id}")
    public ResponseEntity<?> updateAdvisory(@PathVariable Long id, @RequestBody AdvisoryDTO dto) {
        try {
            return ResponseEntity.ok(advisoryService.update(id, dto));
        } catch (Exception e) {
            return ResponseEntity.badRequest()
                    .body(ErrorResponse.builder().message(e.getMessage()).status(400).build());
        }
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<?> deleteAdvisory(@PathVariable Long id) {
        try {
            advisoryService.delete(id);
            return ResponseEntity.ok("Advisory deleted");
        } catch (Exception e) {
            return ResponseEntity.badRequest()
                    .body(ErrorResponse.builder().message(e.getMessage()).status(400).build());
        }
    }
}
