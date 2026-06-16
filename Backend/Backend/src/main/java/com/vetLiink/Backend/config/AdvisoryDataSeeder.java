package com.vetLiink.Backend.config;

import com.vetLiink.Backend.entity.Advisory;
import com.vetLiink.Backend.repository.AdvisoryRepository;
import lombok.AllArgsConstructor;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.stereotype.Component;

import java.time.LocalDateTime;
import java.util.List;

@Component
@AllArgsConstructor
public class AdvisoryDataSeeder implements ApplicationRunner {

    private final AdvisoryRepository advisoryRepository;

    @Override
    public void run(ApplicationArguments args) {
        if (advisoryRepository.count() > 0) {
            return;
        }

        LocalDateTime now = LocalDateTime.now();

        List<Advisory> defaults = List.of(
                Advisory.builder().category(Advisory.Category.TREATMENT).title("Mastitis")
                        .symptoms("Swollen udder, abnormal milk")
                        .treatment("Antibiotics, frequent milking, anti-inflammatory drugs.")
                        .prevention("Hygiene during milking, dry cow therapy.")
                        .createdByName("VetLink").active(true).createdAt(now).updatedAt(now).build(),
                Advisory.builder().category(Advisory.Category.TREATMENT).title("Foot and Mouth Disease")
                        .symptoms("Blisters on mouth/feet, lameness")
                        .treatment("Supportive care, soft food. Vaccination is key.")
                        .prevention("Vaccination, biosecurity.")
                        .createdByName("VetLink").active(true).createdAt(now).updatedAt(now).build(),
                Advisory.builder().category(Advisory.Category.TREATMENT).title("East Coast Fever")
                        .symptoms("Fever, swollen lymph nodes")
                        .treatment("Antiprotozoal drugs (e.g., Parvaquone).")
                        .prevention("Tick control (dipping/spraying).")
                        .createdByName("VetLink").active(true).createdAt(now).updatedAt(now).build(),
                Advisory.builder().category(Advisory.Category.TREATMENT).title("Bloat")
                        .symptoms("Distended abdomen, pain")
                        .treatment("Pass stomach tube, vegetable oil, walk animal.")
                        .prevention("Avoid sudden diet changes.")
                        .createdByName("VetLink").active(true).createdAt(now).updatedAt(now).build(),
                Advisory.builder().category(Advisory.Category.TREATMENT).title("Internal Parasites (Worms)")
                        .symptoms("Weight loss, diarrhea, rough coat")
                        .treatment("Deworming (Albendazole/Ivermectin).")
                        .prevention("Regular deworming schedule.")
                        .createdByName("VetLink").active(true).createdAt(now).updatedAt(now).build(),
                Advisory.builder().category(Advisory.Category.TIPS).title("Clean Water Access")
                        .content("Ensure livestock have access to clean, fresh water at all times to maintain hydration and milk production.")
                        .createdByName("VetLink").active(true).createdAt(now).updatedAt(now).build(),
                Advisory.builder().category(Advisory.Category.TIPS).title("Vaccination Schedule")
                        .content("Keep up with local vaccination schedules for Anthrax, Blackquarter, and FMD.")
                        .createdByName("VetLink").active(true).createdAt(now).updatedAt(now).build(),
                Advisory.builder().category(Advisory.Category.TIPS).title("Nutritional Balance")
                        .content("Provide a balanced diet of forage, concentrates, and minerals directly affecting growth and immunity.")
                        .createdByName("VetLink").active(true).createdAt(now).updatedAt(now).build(),
                Advisory.builder().category(Advisory.Category.TIPS).title("Hygiene & Housing")
                        .content("Clean barns daily to prevent hoof diseases and respiratory infections. Ensure good ventilation.")
                        .createdByName("VetLink").active(true).createdAt(now).updatedAt(now).build(),
                Advisory.builder().category(Advisory.Category.TIPS).title("Quarantine New Animals")
                        .content("Isolate new animals for at least 14 days before mixing them with the herd.")
                        .createdByName("VetLink").active(true).createdAt(now).updatedAt(now).build(),
                Advisory.builder().category(Advisory.Category.RATION).title("Dairy Cattle Feed Basics")
                        .content("Dairy cows need quality forage plus concentrates based on milk production. Use the feed calculator for tailored rations.")
                        .createdByName("VetLink").active(true).createdAt(now).updatedAt(now).build()
        );

        advisoryRepository.saveAll(defaults);
    }
}
