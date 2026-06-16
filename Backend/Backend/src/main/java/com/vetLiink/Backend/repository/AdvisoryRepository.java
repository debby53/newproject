package com.vetLiink.Backend.repository;

import com.vetLiink.Backend.entity.Advisory;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface AdvisoryRepository extends JpaRepository<Advisory, Long> {
    List<Advisory> findByCategoryAndActiveTrueOrderByCreatedAtDesc(Advisory.Category category);
    List<Advisory> findByActiveTrueOrderByCreatedAtDesc();
}
