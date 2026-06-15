package com.vetLiink.Backend.repository;

import com.vetLiink.Backend.entity.UserLessonProgress;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface UserLessonProgressRepository extends JpaRepository<UserLessonProgress, Long> {
    Optional<UserLessonProgress> findByUserTrainingIdAndLessonId(Long userTrainingId, Long lessonId);
    List<UserLessonProgress> findByUserTrainingId(Long userTrainingId);
    long countByUserTrainingIdAndCompletedTrue(Long userTrainingId);
    void deleteByUserTrainingId(Long userTrainingId);

    @Modifying
    @Query("DELETE FROM UserLessonProgress progress WHERE progress.lesson.training.id = :trainingId")
    void deleteByTrainingId(@Param("trainingId") Long trainingId);

    @Modifying
    @Query("DELETE FROM UserLessonProgress progress WHERE progress.lesson.id = :lessonId")
    void deleteByLessonId(@Param("lessonId") Long lessonId);
}
