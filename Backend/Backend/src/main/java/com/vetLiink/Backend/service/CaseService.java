package com.vetLiink.Backend.service;

import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.stream.Collectors;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.vetLiink.Backend.dto.CaseDTO;
import com.vetLiink.Backend.dto.CaseMediaDTO;
import com.vetLiink.Backend.entity.Animal;
import com.vetLiink.Backend.entity.Case;
import com.vetLiink.Backend.entity.Location;
import com.vetLiink.Backend.entity.User;
import com.vetLiink.Backend.repository.AnimalRepository;
import com.vetLiink.Backend.repository.CaseRepository;
import com.vetLiink.Backend.repository.LocationRepository;
import com.vetLiink.Backend.repository.UserRepository;

import lombok.AllArgsConstructor;

@Service
@AllArgsConstructor
public class CaseService {
    private final CaseRepository caseRepository;
    private final AnimalRepository animalRepository;
    private final UserRepository userRepository;
    private final LocationRepository locationRepository;
    private final LocationService locationService;
    private final NotificationService notificationService;

    @Transactional
    public CaseDTO createCase(CaseDTO caseDTO) {
        Animal animal = animalRepository.findById(caseDTO.getAnimalId())
                .orElseThrow(() -> new RuntimeException("Animal not found"));
        User farmer = userRepository.findById(caseDTO.getFarmerId())
                .orElseThrow(() -> new RuntimeException("Farmer not found"));
        
        // Use farmer's location for the case
        // Location should be set during farmer signup, so this should always exist
        if (farmer.getLocation() == null) {
            throw new RuntimeException("Farmer has no location set. Please update your profile with your location.");
        }
        // Load a managed Location entity (farmer.getLocation() may be a lazy proxy; DTO mapping needs initialized data)
        Location location = locationRepository.findById(farmer.getLocation().getId())
                .orElseThrow(() -> new RuntimeException("Farmer location not found"));

        Case newCase = Case.builder()
                .farmer(farmer)
                .animal(animal)
                .location(location)
                .title(caseDTO.getTitle())
                .description(caseDTO.getDescription())
                .caseType(caseDTO.getCaseType())
                .status(Case.CaseStatus.OPEN)
                .severity(caseDTO.getSeverity())
                .build();

        Case savedCase = caseRepository.save(newCase);
        
        // Notify about new case creation
        try {
            notificationService.createNotification(
                    farmer.getId(),
                    "Case Created Successfully",
                    "Your case '" + caseDTO.getTitle() + "' has been registered",
                    "INFO"
            );
        } catch (Exception e) {
            // Log but don't fail if notification fails
            System.err.println("Failed to create notification for case creation: " + e.getMessage());
        }
        
        return convertToDTO(savedCase);
    }

    @Transactional(readOnly = true)
    public CaseDTO getCaseById(Long id) {
        Case caze = caseRepository.findById(id).orElseThrow(() -> new RuntimeException("Case not found"));
        return convertToDTO(caze);
    }

    @Transactional(readOnly = true)
    public List<CaseDTO> getAllCases() {
        return caseRepository.findAll().stream()
                .map(this::convertToDTO)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public List<CaseDTO> getCasesByFarmerId(Long farmerId) {
        return caseRepository.findByFarmerId(farmerId).stream()
                .map(this::convertToDTO)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public List<CaseDTO> getCasesByVeterinarianId(Long veterinarianId) {
        return caseRepository.findByVeterinarianId(veterinarianId).stream()
                .map(this::convertToDTO)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public List<CaseDTO> getCasesByCAHWId(Long cahwId) {
        return caseRepository.findByCahwId(cahwId).stream()
                .map(this::convertToDTO)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public List<CaseDTO> getAvailableCasesByLocation(Long locationId) {
        // Get all cases in this location that are either OPEN or ASSIGNED
        return caseRepository.findByLocationId(locationId).stream()
                .filter(c -> c.getStatus() == Case.CaseStatus.OPEN || c.getStatus() == Case.CaseStatus.ASSIGNED)
                .map(this::convertToDTO)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public List<CaseDTO> getEscalatedCases() {
        // Get all escalated cases
        return caseRepository.findAll().stream()
                .filter(c -> c.getIsEscalated() != null && c.getIsEscalated())
                .map(this::convertToDTO)
                .collect(Collectors.toList());
    }

    // Get cases in the same sector/location as the veterinarian/CAHW
    @Transactional(readOnly = true)
    public List<CaseDTO> getCasesByVeterinarianLocation(Long veterinarianId) {
        User veterinarian = userRepository.findById(veterinarianId)
                .orElseThrow(() -> new RuntimeException("Veterinarian not found"));
        
        String sectorLabel = resolveUserSectorLabel(veterinarian);
        if (sectorLabel == null) {
            return List.of(); // Return empty list if veterinarian has no location
        }
        
        return caseRepository.findAll().stream()
                .filter(c -> sameSectorLabel(resolveCaseSectorLabel(c), sectorLabel))
                .map(this::convertToDTO)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public List<CaseDTO> getEscalatedCasesByVeterinarianLocation(Long veterinarianId) {
        User veterinarian = userRepository.findById(veterinarianId)
                .orElseThrow(() -> new RuntimeException("Veterinarian not found"));
        
        String sectorLabel = resolveUserSectorLabel(veterinarian);
        if (sectorLabel == null) {
            return List.of(); // Return empty list if veterinarian has no location
        }
        
        return caseRepository.findAll().stream()
                .filter(c -> sameSectorLabel(resolveCaseSectorLabel(c), sectorLabel))
                .filter(c -> c.getIsEscalated() != null && c.getIsEscalated())
                .map(this::convertToDTO)
                .collect(Collectors.toList());
    }

    // Get cases in the same sector/location as the CAHW
    @Transactional(readOnly = true)
    public List<CaseDTO> getCasesByCAHWLocation(Long cahwId) {
        User cahw = userRepository.findById(cahwId)
                .orElseThrow(() -> new RuntimeException("CAHW not found"));
        
        String sectorLabel = resolveUserSectorLabel(cahw);
        if (sectorLabel == null) {
            return List.of(); // Return empty list if CAHW has no location
        }
        
        return caseRepository.findAll().stream()
                .filter(c -> sameSectorLabel(resolveCaseSectorLabel(c), sectorLabel))
                .map(this::convertToDTO)
                .collect(Collectors.toList());
    }

    @Transactional
    public CaseDTO assignToCAHW(Long caseId, Long cahwId) {
        Case caze = caseRepository.findById(caseId).orElseThrow(() -> new RuntimeException("Case not found"));
        User cahw = userRepository.findById(cahwId).orElseThrow(() -> new RuntimeException("CAHW not found"));

        // Validate CAHW is in the same sector as the case
        if (!sameSectorLabel(resolveUserSectorLabel(cahw), resolveCaseSectorLabel(caze))) {
            throw new RuntimeException("CAHW must be in the same sector to be assigned cases");
        }

        caze.setCahw(cahw);
        caze.setStatus(Case.CaseStatus.ASSIGNED);
        Case updatedCase = caseRepository.save(caze);
        
        // Notify the CAHW about the assignment
        try {
            notificationService.createNotification(
                    cahw.getId(),
                    "Case Assigned to You",
                    "Case '" + caze.getTitle() + "' has been assigned to you",
                    "ALERT"
            );
        } catch (Exception e) {
            System.err.println("Failed to notify CAHW: " + e.getMessage());
        }
        
        // Notify the farmer about the assignment
        try {
            notificationService.createNotification(
                    caze.getFarmer().getId(),
                    "Case Assigned to CAHW",
                    "Your case '" + caze.getTitle() + "' has been assigned to " + cahw.getName(),
                    "INFO"
            );
        } catch (Exception e) {
            System.err.println("Failed to notify farmer: " + e.getMessage());
        }
        
        return convertToDTO(updatedCase);
    }

    @Transactional
    public CaseDTO assignToVeterinarian(Long caseId, Long veterinarianId) {
        Case caze = caseRepository.findById(caseId).orElseThrow(() -> new RuntimeException("Case not found"));
        User vet = userRepository.findById(veterinarianId).orElseThrow(() -> new RuntimeException("Veterinarian not found"));

        if (!sameSectorLabel(resolveUserSectorLabel(vet), resolveCaseSectorLabel(caze))) {
            throw new RuntimeException("Veterinarian must be in the same sector as the case");
        }
        
        caze.setVeterinarian(vet);
        caze.setStatus(Case.CaseStatus.ASSIGNED);
        Case updatedCase = caseRepository.save(caze);
        
        // Notify the veterinarian about the assignment
        try {
            notificationService.createNotification(
                    vet.getId(),
                    "Case Assigned to You",
                    "Case '" + caze.getTitle() + "' has been assigned to you",
                    "ALERT"
            );
        } catch (Exception e) {
            System.err.println("Failed to notify veterinarian: " + e.getMessage());
        }
        
        // Notify the CAHW if assigned
        if (caze.getCahw() != null) {
            try {
                notificationService.createNotification(
                        caze.getCahw().getId(),
                        "Veterinarian Assigned",
                        "Veterinarian " + vet.getName() + " has been assigned to case '" + caze.getTitle() + "'",
                        "INFO"
                );
            } catch (Exception e) {
                System.err.println("Failed to notify CAHW: " + e.getMessage());
            }
        }
        
        // Notify the farmer
        try {
            notificationService.createNotification(
                    caze.getFarmer().getId(),
                    "Veterinarian Assigned",
                    "Veterinarian " + vet.getName() + " has been assigned to your case '" + caze.getTitle() + "'",
                    "INFO"
            );
        } catch (Exception e) {
            System.err.println("Failed to notify farmer: " + e.getMessage());
        }
        
        return convertToDTO(updatedCase);
    }

    @Transactional
    public CaseDTO updateCase(Long caseId, CaseDTO caseDTO) {
        Case caze = caseRepository.findById(caseId).orElseThrow(() -> new RuntimeException("Case not found"));
        
        String previousStatus = caze.getStatus().toString();
        
        caze.setTitle(caseDTO.getTitle());
        caze.setDescription(caseDTO.getDescription());
        caze.setCaseType(caseDTO.getCaseType());
        caze.setDiagnosis(caseDTO.getDiagnosis());
        caze.setTreatment(caseDTO.getTreatment());
        caze.setSeverity(caseDTO.getSeverity());
        
        if (caseDTO.getStatus() != null) {
            caze.setStatus(Case.CaseStatus.valueOf(caseDTO.getStatus()));
        }

        Case updatedCase = caseRepository.save(caze);
        
        // Notify relevant users about status changes
        if (!previousStatus.equals(updatedCase.getStatus().toString())) {
            String statusChangeMessage = String.format("Case '%s' status changed to %s", caze.getTitle(), updatedCase.getStatus());
            
            // Notify farmer
            try {
                notificationService.createNotification(
                        caze.getFarmer().getId(),
                        "Case Status Updated",
                        statusChangeMessage,
                        "INFO"
                );
            } catch (Exception e) {
                System.err.println("Failed to notify farmer about status change: " + e.getMessage());
            }
            
            // Notify CAHW if assigned
            if (caze.getCahw() != null) {
                try {
                    notificationService.createNotification(
                            caze.getCahw().getId(),
                            "Case Status Updated",
                            statusChangeMessage,
                            "INFO"
                    );
                } catch (Exception e) {
                    System.err.println("Failed to notify CAHW about status change: " + e.getMessage());
                }
            }
            
            // Notify veterinarian if assigned
            if (caze.getVeterinarian() != null) {
                try {
                    notificationService.createNotification(
                            caze.getVeterinarian().getId(),
                            "Case Status Updated",
                            statusChangeMessage,
                            "INFO"
                    );
                } catch (Exception e) {
                    System.err.println("Failed to notify veterinarian about status change: " + e.getMessage());
                }
            }

            notifySectorStakeholders(
                    updatedCase,
                    "Case Status Updated",
                    statusChangeMessage,
                    null
            );
        }
        
        return convertToDTO(updatedCase);
    }

    public void deleteCase(Long caseId) {
        caseRepository.deleteById(caseId);
    }

    // Mark case as received by veterinarian/CAHW
    @Transactional
    public CaseDTO markCaseAsReceived(Long caseId, Long userId) {
        Case caze = caseRepository.findById(caseId)
                .orElseThrow(() -> new RuntimeException("Case not found"));
        
        // Assign the user if provided and not already assigned
        if (userId != null) {
            User user = userRepository.findById(userId)
                    .orElseThrow(() -> new RuntimeException("User not found"));
            
            if (user.getRole() == User.UserRole.VETERINARIAN) {
                if (!sameSectorLabel(resolveUserSectorLabel(user), resolveCaseSectorLabel(caze))) {
                    throw new RuntimeException("Veterinarian must be in the same sector as the case");
                }
                if (caze.getVeterinarian() == null) {
                    caze.setVeterinarian(user);
                }
            } else if (user.getRole() == User.UserRole.CAHW) {
                if (!sameSectorLabel(resolveUserSectorLabel(user), resolveCaseSectorLabel(caze))) {
                    throw new RuntimeException("CAHW must be in the same sector as the case");
                }
                if (caze.getCahw() == null) {
                    caze.setCahw(user);
                }
            }
        }
        
        caze.setStatus(Case.CaseStatus.RECEIVED);
        Case updatedCase = caseRepository.save(caze);
        
        // Notify farmer that case was received
        try {
            String handlerRole = "provider";
            if (caze.getVeterinarian() != null) handlerRole = "veterinarian";
            else if (caze.getCahw() != null) handlerRole = "CAHW";
            
            String message = "Your case '" + caze.getTitle() + "' has been received by " + handlerRole;
            
            notificationService.createNotification(
                    caze.getFarmer().getId(),
                    "Case Received",
                    message,
                    "SUCCESS"
            );
        } catch (Exception e) {
            System.err.println("Failed to notify farmer about case received: " + e.getMessage());
        }

        notifySectorStakeholders(
                updatedCase,
                "Case Status Updated",
                String.format("Case '%s' status changed to RECEIVED", caze.getTitle()),
                userId
        );
        
        return convertToDTO(updatedCase);
    }

    // Mark case as completed with diagnosis and treatment
    @Transactional
    public CaseDTO markCaseAsCompleted(Long caseId, CaseDTO caseDTO) {
        Case caze = caseRepository.findById(caseId)
                .orElseThrow(() -> new RuntimeException("Case not found"));
        
        // Update assignments if provided in DTO
        if (caseDTO.getVeterinarianId() != null) {
            User vet = userRepository.findById(caseDTO.getVeterinarianId())
                    .orElseThrow(() -> new RuntimeException("Veterinarian not found"));
            caze.setVeterinarian(vet);
        }
        
        if (caseDTO.getCahwId() != null) {
            User cahw = userRepository.findById(caseDTO.getCahwId())
                    .orElseThrow(() -> new RuntimeException("CAHW not found"));
            caze.setCahw(cahw);
        }
        
        caze.setStatus(Case.CaseStatus.COMPLETED);
        caze.setDiagnosis(caseDTO.getDiagnosis());
        caze.setTreatment(caseDTO.getTreatment());
        caze.setResolution(caseDTO.getResolution());
        caze.setResolvedAt(java.time.LocalDateTime.now());
        
        Case updatedCase = caseRepository.save(caze);
        
        // Notify farmer that case was completed
        try {
            String message = "Your case '" + caze.getTitle() + "' has been completed. " +
                    "Diagnosis: " + caze.getDiagnosis() + ". " +
                    "Treatment: " + caze.getTreatment();
            notificationService.createNotification(
                    caze.getFarmer().getId(),
                    "Case Completed",
                    message,
                    "SUCCESS"
            );
        } catch (Exception e) {
            System.err.println("Failed to notify farmer about case completion: " + e.getMessage());
        }

        notifySectorStakeholders(
                updatedCase,
                "Case Completed",
                String.format("Case '%s' has been marked COMPLETED", caze.getTitle()),
                caseDTO.getCahwId() != null ? caseDTO.getCahwId() : caseDTO.getVeterinarianId()
        );
        
        return convertToDTO(updatedCase);
    }

    // Escalate case to veterinarians in the same sector/location
    @Transactional
    public CaseDTO escalateCaseToVeterinarians(Long caseId, String escalationReason) {
        Case caze = caseRepository.findById(caseId)
                .orElseThrow(() -> new RuntimeException("Case not found"));
        
        // Only CAHW can escalate cases
        // This will be validated in the controller
        
        // Mark case as escalated
        caze.setIsEscalated(true);
        caze.setEscalatedAt(java.time.LocalDateTime.now());
        caze.setEscalationReason(escalationReason);

        Case updatedCase = caseRepository.save(caze);
        
        String caseSectorLabel = resolveCaseSectorLabel(caze);
        List<User> veterinariansInSector = getVeterinariansInSector(caseSectorLabel);

        // Notify all veterinarians in the sector
        for (User vet : veterinariansInSector) {
            try {
                String message = "Case '" + caze.getTitle() + "' has been escalated by CAHW " + 
                        (caze.getCahw() != null ? caze.getCahw().getName() : "Unknown") + 
                        ". Reason: " + escalationReason;
                notificationService.createNotification(
                        vet.getId(),
                        "Case Escalated - Action Required",
                        message,
                        "ALERT"
                );
            } catch (Exception e) {
                System.err.println("Failed to notify veterinarian: " + e.getMessage());
            }
        }
        
        // Notify farmer about escalation
        try {
            String message = "Your case '" + caze.getTitle() + "' has been escalated to veterinarians for expert consultation.";
            notificationService.createNotification(
                    caze.getFarmer().getId(),
                    "Case Escalated",
                    message,
                    "INFO"
            );
        } catch (Exception e) {
            System.err.println("Failed to notify farmer about escalation: " + e.getMessage());
        }
        
        return convertToDTO(updatedCase);
    }
    

    private CaseDTO convertToDTO(Case caze) {
        // Convert media if present
        List<CaseMediaDTO> mediaList = null;
        if (caze.getMedia() != null && !caze.getMedia().isEmpty()) {
            mediaList = caze.getMedia().stream().map(media -> 
                CaseMediaDTO.builder()
                    .id(media.getId())
                    .caseId(media.getCaze().getId())
                    .mediaType(media.getMediaType().toString())
                    .fileUrl(media.getFileUrl())
                    .fileName(media.getFileName())
                    .description(media.getDescription())
                    .fileSizeBytes(media.getFileSizeBytes())
                    .uploadedAt(media.getUploadedAt())
                    .uploadedByUserId(media.getUploadedByUserId())
                    .build()
            ).collect(Collectors.toList());
        }

        return CaseDTO.builder()
                .id(caze.getId())
                .farmerId(caze.getFarmer() != null ? caze.getFarmer().getId() : null)
                .farmerName(caze.getFarmer() != null ? caze.getFarmer().getName() : "Unknown")
                .farmerPhone(caze.getFarmer() != null ? caze.getFarmer().getPhoneNumber() : null)
                .farmerLocationName(caze.getFarmer() != null && caze.getFarmer().getLocation() != null
                        ? caze.getFarmer().getLocation().getDisplayName()
                        : null)
                .animalId(caze.getAnimal() != null ? caze.getAnimal().getId() : null)
                .animalName(caze.getAnimal() != null ? caze.getAnimal().getName() : "Unknown")
                .animalType(caze.getAnimal() != null ? caze.getAnimal().getType() : "Unknown")
                .veterinarianId(caze.getVeterinarian() != null ? caze.getVeterinarian().getId() : null)
                .veterinarianName(caze.getVeterinarian() != null ? caze.getVeterinarian().getName() : null)
                .veterinarianPhone(caze.getVeterinarian() != null ? caze.getVeterinarian().getPhoneNumber() : null)
                .cahwId(caze.getCahw() != null ? caze.getCahw().getId() : null)
                .cahwName(caze.getCahw() != null ? caze.getCahw().getName() : null)
                .cahwPhone(caze.getCahw() != null ? caze.getCahw().getPhoneNumber() : null)
                .locationId(caze.getLocation() != null ? caze.getLocation().getId() : null)
                .locationName(caze.getLocation() != null ? caze.getLocation().getDisplayName() : null)
                .sectorName(resolveCaseSectorLabel(caze))
                .title(caze.getTitle())
                .description(caze.getDescription())
                .caseType(caze.getCaseType())
                .status(caze.getStatus().toString())
                .severity(caze.getSeverity())
                .diagnosis(caze.getDiagnosis())
                .treatment(caze.getTreatment())
                .resolution(caze.getResolution())
                .createdAt(caze.getCreatedAt())
                .updatedAt(caze.getUpdatedAt())
                .resolvedAt(caze.getResolvedAt())
                .isEscalated(caze.getIsEscalated())
                .escalatedAt(caze.getEscalatedAt())
                .escalationReason(caze.getEscalationReason())
                .escalatedVeterinarianNames(caze.getIsEscalated() != null && caze.getIsEscalated()
                        ? getVeterinariansInSector(resolveCaseSectorLabel(caze)).stream()
                                .map(User::getName)
                                .collect(Collectors.toList())
                        : List.of())
                .media(mediaList)
                .build();
    }

    private String resolveUserSectorLabel(User user) {
        if (user == null) {
            return null;
        }

        if (user.getSector() != null && !user.getSector().isBlank()) {
            return user.getSector().trim();
        }

        return resolveSectorLabel(user.getLocation());
    }

    private String resolveCaseSectorLabel(Case caze) {
        if (caze == null) {
            return null;
        }

        if (caze.getFarmer() != null && caze.getFarmer().getSector() != null && !caze.getFarmer().getSector().isBlank()) {
            return caze.getFarmer().getSector().trim();
        }

        return resolveSectorLabel(caze.getLocation());
    }

    private String resolveSectorLabel(Location location) {
        if (location == null) {
            return null;
        }

        Location sector = locationService.getSectorLocation(location);
        if (sector == null) {
            return null;
        }

        if (sector.getDisplayName() != null && !sector.getDisplayName().isBlank()) {
            return sector.getDisplayName().trim();
        }

        if (sector.getName() != null && !sector.getName().isBlank()) {
            return sector.getName().trim();
        }

        return null;
    }

    private boolean sameSectorLabel(String first, String second) {
        if (first == null || second == null) {
            return false;
        }
        return normalizeLocationToken(first).equals(normalizeLocationToken(second));
    }

    private List<User> getVeterinariansInSector(String sectorLabel) {
        if (sectorLabel == null || sectorLabel.isBlank()) {
            return List.of();
        }

        return userRepository.findByRole(User.UserRole.VETERINARIAN).stream()
                .filter(vet -> Boolean.TRUE.equals(vet.getActive()))
                .filter(vet -> sameSectorLabel(resolveUserSectorLabel(vet), sectorLabel))
                .collect(Collectors.toList());
    }

    private void notifySectorStakeholders(Case caze, String title, String message, Long actorUserId) {
        String sectorLabel = resolveCaseSectorLabel(caze);
        java.util.Set<Long> notifiedUserIds = new java.util.HashSet<>();

        if (actorUserId != null) {
            notifiedUserIds.add(actorUserId);
        }
        if (caze.getFarmer() != null) {
            notifiedUserIds.add(caze.getFarmer().getId());
        }
        if (caze.getCahw() != null) {
            notifiedUserIds.add(caze.getCahw().getId());
        }
        if (caze.getVeterinarian() != null) {
            notifiedUserIds.add(caze.getVeterinarian().getId());
        }

        for (User vet : getVeterinariansInSector(sectorLabel)) {
            if (notifiedUserIds.contains(vet.getId())) {
                continue;
            }
            try {
                notificationService.createNotification(vet.getId(), title, message, "INFO");
                notifiedUserIds.add(vet.getId());
            } catch (Exception e) {
                System.err.println("Failed to notify sector veterinarian: " + e.getMessage());
            }
        }

        userRepository.findByRole(User.UserRole.CAHW).stream()
                .filter(cahw -> Boolean.TRUE.equals(cahw.getActive()))
                .filter(cahw -> sameSectorLabel(resolveUserSectorLabel(cahw), sectorLabel))
                .forEach(cahw -> {
                    if (notifiedUserIds.contains(cahw.getId())) {
                        return;
                    }
                    try {
                        notificationService.createNotification(cahw.getId(), title, message, "INFO");
                    } catch (Exception e) {
                        System.err.println("Failed to notify sector CAHW: " + e.getMessage());
                    }
                });
    }

    private String normalizeLocationToken(String value) {
        if (value == null) {
            return null;
        }
        return value.toLowerCase()
                .replaceAll("[^a-z0-9]+", "");
    }
    public List<Map<String, Object>> getCaseTrends() {
        Map<String, Map<String, Integer>> trends = new TreeMap<>(); // Sorted by month
        List<Case> cases = caseRepository.findAll();
        
        for (Case c : cases) {
            String month = c.getCreatedAt().getYear() + "-" + String.format("%02d", c.getCreatedAt().getMonthValue());
            trends.putIfAbsent(month, new HashMap<>(Map.of("cases", 0, "resolved", 0)));
            
            Map<String, Integer> entry = trends.get(month);
            entry.put("cases", entry.get("cases") + 1);
            
            if (c.getStatus() == Case.CaseStatus.COMPLETED || c.getStatus() == Case.CaseStatus.RESOLVED || c.getStatus() == Case.CaseStatus.CLOSED) {
                entry.put("resolved", entry.get("resolved") + 1);
            }
        }
        
        return trends.entrySet().stream()
            .map(e -> Map.of("name", (Object)e.getKey(), "cases", e.getValue().get("cases"), "resolved", e.getValue().get("resolved")))
            .collect(Collectors.toList());
    }

    public List<Map<String, Object>> getCaseTypeDistribution() {
        Map<String, Long> distribution = caseRepository.findAll().stream()
                .collect(Collectors.groupingBy(Case::getCaseType, Collectors.counting()));
        
        return distribution.entrySet().stream()
                .map(e -> Map.of("name", (Object)e.getKey(), "value", e.getValue()))
                .collect(Collectors.toList());
    }
}
