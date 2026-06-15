package com.vetLiink.Backend.service;

import com.vetLiink.Backend.dto.AnimalDTO;
import com.vetLiink.Backend.entity.Animal;
import com.vetLiink.Backend.entity.HealthRecord;
import com.vetLiink.Backend.entity.User;
import com.vetLiink.Backend.repository.AnimalRepository;
import com.vetLiink.Backend.repository.HealthRecordRepository;
import com.vetLiink.Backend.repository.UserRepository;
import lombok.AllArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.stream.Collectors;

@Service
@AllArgsConstructor
public class AnimalService {
    private final AnimalRepository animalRepository;
    private final UserRepository userRepository;
    private final HealthRecordRepository healthRecordRepository;

    public AnimalDTO createAnimal(AnimalDTO animalDTO) {
        if (animalDTO.getAge() != null && animalDTO.getAge() < 0) {
            throw new RuntimeException("Date of birth cannot be in the future");
        }

        User farmer = userRepository.findById(animalDTO.getFarmerId())
                .orElseThrow(() -> new RuntimeException("Farmer not found"));

        Animal newAnimal = Animal.builder()
                .name(animalDTO.getName())
                .type(animalDTO.getType())
                .breed(animalDTO.getBreed())
                .age(animalDTO.getAge())
                .gender(animalDTO.getGender())
                .farmer(farmer)
                .healthStatus(animalDTO.getHealthStatus())
                .weight(animalDTO.getWeight())
                .specificAttributes(animalDTO.getSpecificAttributes())
                .build();

        Animal savedAnimal = animalRepository.save(newAnimal);
        return convertToDTO(savedAnimal);
    }

    public AnimalDTO getAnimalById(Long id) {
        Animal animal = animalRepository.findById(id).orElseThrow(() -> new RuntimeException("Animal not found"));
        return convertToDTO(animal);
    }

    public List<AnimalDTO> getAnimalsByFarmerId(Long farmerId) {
        return animalRepository.findByFarmerId(farmerId).stream()
                .map(this::convertToDTO)
                .collect(Collectors.toList());
    }

    @Transactional
    public AnimalDTO updateAnimal(Long animalId, AnimalDTO animalDTO) {
        if (animalDTO.getAge() != null && animalDTO.getAge() < 0) {
            throw new RuntimeException("Date of birth cannot be in the future");
        }

        Animal animal = animalRepository.findById(animalId).orElseThrow(() -> new RuntimeException("Animal not found"));
        
        animal.setName(animalDTO.getName());
        animal.setType(animalDTO.getType());
        animal.setBreed(animalDTO.getBreed());
        animal.setAge(animalDTO.getAge());
        animal.setGender(animalDTO.getGender());
        animal.setHealthStatus(animalDTO.getHealthStatus());
        animal.setWeight(animalDTO.getWeight());
        animal.setSpecificAttributes(animalDTO.getSpecificAttributes());

        Animal updatedAnimal = animalRepository.save(animal);
        syncLatestHealthRecord(updatedAnimal);
        return convertToDTO(updatedAnimal);
    }

    private void syncLatestHealthRecord(Animal animal) {
        List<HealthRecord> records = healthRecordRepository.findByAnimalIdOrderByRecordDateDesc(animal.getId());
        if (records.isEmpty()) {
            if (animal.getWeight() != null || animal.getAge() != null) {
                healthRecordRepository.save(HealthRecord.builder()
                        .animal(animal)
                        .recordType("Profile Update")
                        .details(buildProfileDetails(animal))
                        .diagnosis(animal.getHealthStatus() != null ? animal.getHealthStatus() : "healthy")
                        .weight(animal.getWeight())
                        .build());
            }
            return;
        }

        HealthRecord latest = records.get(0);
        latest.setWeight(animal.getWeight());
        latest.setDetails(buildProfileDetails(animal));
        if (animal.getHealthStatus() != null) {
            latest.setDiagnosis(animal.getHealthStatus());
        }
        healthRecordRepository.save(latest);
    }

    private String buildProfileDetails(Animal animal) {
        StringBuilder details = new StringBuilder("Animal profile: ");
        if (animal.getAge() != null) {
            details.append("Age ").append(animal.getAge()).append(" year(s)");
        }
        if (animal.getWeight() != null) {
            if (animal.getAge() != null) {
                details.append(", ");
            }
            details.append("Weight ").append(animal.getWeight()).append(" kg");
        }
        if (animal.getHealthStatus() != null) {
            details.append(" — Status: ").append(animal.getHealthStatus());
        }
        return details.toString();
    }

    public void deleteAnimal(Long animalId) {
        animalRepository.deleteById(animalId);
    }

    private AnimalDTO convertToDTO(Animal animal) {
        return AnimalDTO.builder()
                .id(animal.getId())
                .name(animal.getName())
                .type(animal.getType())
                .breed(animal.getBreed())
                .age(animal.getAge())
                .gender(animal.getGender())
                .farmerId(animal.getFarmer().getId())
                .healthStatus(animal.getHealthStatus())
                .weight(animal.getWeight())
                .specificAttributes(animal.getSpecificAttributes())
                .build();
    }
}
