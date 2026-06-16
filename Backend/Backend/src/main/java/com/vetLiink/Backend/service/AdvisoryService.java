package com.vetLiink.Backend.service;

import com.vetLiink.Backend.dto.AdvisoryDTO;
import com.vetLiink.Backend.entity.Advisory;
import com.vetLiink.Backend.entity.User;
import com.vetLiink.Backend.repository.AdvisoryRepository;
import com.vetLiink.Backend.security.UserStatusChecker;
import lombok.AllArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;
import java.util.stream.Collectors;

@Service
@AllArgsConstructor
public class AdvisoryService {

    private final AdvisoryRepository advisoryRepository;
    private final UserStatusChecker userStatusChecker;

    @Transactional(readOnly = true)
    public List<AdvisoryDTO> getAdvisories(String category) {
        if (category != null && !category.isBlank()) {
            Advisory.Category cat = Advisory.Category.valueOf(category.toUpperCase());
            return advisoryRepository.findByCategoryAndActiveTrueOrderByCreatedAtDesc(cat)
                    .stream()
                    .map(this::toDTO)
                    .collect(Collectors.toList());
        }
        return advisoryRepository.findByActiveTrueOrderByCreatedAtDesc()
                .stream()
                .map(this::toDTO)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public AdvisoryDTO getById(Long id) {
        Advisory advisory = advisoryRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Advisory not found"));
        return toDTO(advisory);
    }

    @Transactional
    public AdvisoryDTO create(AdvisoryDTO dto) {
        User creator = requireManager();
        validateForCategory(dto);

        Advisory advisory = Advisory.builder()
                .category(Advisory.Category.valueOf(dto.getCategory().toUpperCase()))
                .title(dto.getTitle().trim())
                .content(trimOrNull(dto.getContent()))
                .symptoms(trimOrNull(dto.getSymptoms()))
                .treatment(trimOrNull(dto.getTreatment()))
                .prevention(trimOrNull(dto.getPrevention()))
                .location(trimOrNull(dto.getLocation()))
                .createdById(creator.getId())
                .createdByName(creator.getName())
                .active(true)
                .createdAt(LocalDateTime.now())
                .updatedAt(LocalDateTime.now())
                .build();

        return toDTO(advisoryRepository.save(advisory));
    }

    @Transactional
    public AdvisoryDTO update(Long id, AdvisoryDTO dto) {
        requireManager();
        Advisory advisory = advisoryRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Advisory not found"));

        if (dto.getCategory() != null) {
            advisory.setCategory(Advisory.Category.valueOf(dto.getCategory().toUpperCase()));
        }
        if (dto.getTitle() != null) {
            advisory.setTitle(dto.getTitle().trim());
        }
        if (dto.getContent() != null) {
            advisory.setContent(trimOrNull(dto.getContent()));
        }
        if (dto.getSymptoms() != null) {
            advisory.setSymptoms(trimOrNull(dto.getSymptoms()));
        }
        if (dto.getTreatment() != null) {
            advisory.setTreatment(trimOrNull(dto.getTreatment()));
        }
        if (dto.getPrevention() != null) {
            advisory.setPrevention(trimOrNull(dto.getPrevention()));
        }
        if (dto.getLocation() != null) {
            advisory.setLocation(trimOrNull(dto.getLocation()));
        }
        if (dto.getActive() != null) {
            advisory.setActive(dto.getActive());
        }
        advisory.setUpdatedAt(LocalDateTime.now());

        validateEntity(advisory);
        return toDTO(advisoryRepository.save(advisory));
    }

    @Transactional
    public void delete(Long id) {
        requireManager();
        if (!advisoryRepository.existsById(id)) {
            throw new RuntimeException("Advisory not found");
        }
        advisoryRepository.deleteById(id);
    }

    private User requireManager() {
        User user = userStatusChecker.getCurrentUser()
                .orElseThrow(() -> new RuntimeException("Authentication required"));
        if (user.getRole() != User.UserRole.ADMIN && user.getRole() != User.UserRole.VETERINARIAN) {
            throw new RuntimeException("Only administrators and veterinarians can manage advisories");
        }
        return user;
    }

    private void validateForCategory(AdvisoryDTO dto) {
        if (dto.getCategory() == null || dto.getCategory().isBlank()) {
            throw new RuntimeException("Category is required");
        }
        if (dto.getTitle() == null || dto.getTitle().isBlank()) {
            throw new RuntimeException("Title is required");
        }
        validateEntity(Advisory.builder()
                .category(Advisory.Category.valueOf(dto.getCategory().toUpperCase()))
                .title(dto.getTitle())
                .content(dto.getContent())
                .symptoms(dto.getSymptoms())
                .treatment(dto.getTreatment())
                .prevention(dto.getPrevention())
                .build());
    }

    private void validateEntity(Advisory advisory) {
        Advisory.Category category = advisory.getCategory();
        switch (category) {
            case TREATMENT -> {
                if (isBlank(advisory.getSymptoms()) || isBlank(advisory.getTreatment()) || isBlank(advisory.getPrevention())) {
                    throw new RuntimeException("Treatment advisories require symptoms, treatment, and prevention");
                }
            }
            case TIPS, RATION -> {
                if (isBlank(advisory.getContent())) {
                    throw new RuntimeException("Content is required for this advisory category");
                }
            }
            case OUTBREAK -> {
                if (isBlank(advisory.getContent())) {
                    throw new RuntimeException("Outbreak advisories require a description");
                }
            }
            default -> throw new RuntimeException("Invalid category");
        }
    }

    private boolean isBlank(String value) {
        return value == null || value.trim().isEmpty();
    }

    private String trimOrNull(String value) {
        if (value == null) return null;
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private AdvisoryDTO toDTO(Advisory advisory) {
        return AdvisoryDTO.builder()
                .id(advisory.getId())
                .category(advisory.getCategory().name())
                .title(advisory.getTitle())
                .content(advisory.getContent())
                .symptoms(advisory.getSymptoms())
                .treatment(advisory.getTreatment())
                .prevention(advisory.getPrevention())
                .location(advisory.getLocation())
                .createdById(advisory.getCreatedById())
                .createdByName(advisory.getCreatedByName())
                .active(advisory.getActive())
                .createdAt(advisory.getCreatedAt() != null ? advisory.getCreatedAt().toString() : null)
                .updatedAt(advisory.getUpdatedAt() != null ? advisory.getUpdatedAt().toString() : null)
                .build();
    }
}
