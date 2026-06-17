package com.vetLiink.Backend.service;

import java.util.List;
import java.util.stream.Collectors;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.vetLiink.Backend.dto.LessonDTO;
import com.vetLiink.Backend.dto.LessonProgressDTO;
import com.vetLiink.Backend.dto.UserLessonProgressDTO;
import com.vetLiink.Backend.entity.Lesson;
import com.vetLiink.Backend.entity.Training;
import com.vetLiink.Backend.entity.UserLessonProgress;
import com.vetLiink.Backend.entity.UserTraining;
import com.vetLiink.Backend.repository.LessonRepository;
import com.vetLiink.Backend.repository.TrainingRepository;
import com.vetLiink.Backend.repository.UserLessonProgressRepository;
import com.vetLiink.Backend.repository.UserTrainingRepository;

@Service
@Transactional
public class LessonService {

    @Autowired
    private LessonRepository lessonRepository;

    @Autowired
    private TrainingRepository trainingRepository;

    @Autowired
    private UserTrainingRepository userTrainingRepository;

    @Autowired
    private UserLessonProgressRepository userLessonProgressRepository;

    @Autowired
    private CertificationService certificationService;

    /**
     * Create a new lesson for a training course.
     */
    public Lesson createLesson(Long trainingId, Lesson lessonData) {
        Training training = trainingRepository.findById(trainingId)
                .orElseThrow(() -> new RuntimeException("Training not found"));

        // Set default sequence order if not provided
        if (lessonData.getSequenceOrder() == null) {
            List<Lesson> existing = lessonRepository.findByTrainingIdOrderBySequenceOrderAsc(trainingId);
            lessonData.setSequenceOrder(existing.size() + 1);
        }

        lessonData.setTraining(training);
        Lesson savedLesson = lessonRepository.save(lessonData);
        
        // Update lesson count in parent training
        training.setLessons(training.getLessons() != null ? training.getLessons() + 1 : 1);
        trainingRepository.save(training);
        
        return savedLesson;
    }

    /**
     * Get all lessons for a training course.
     */
    @Transactional(readOnly = true)
    public List<LessonDTO> getLessonsByTraining(Long trainingId) {
        return lessonRepository.findByTrainingIdOrderBySequenceOrderAsc(trainingId).stream()
                .map(this::toLessonDTO)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public LessonDTO getLessonDto(Long lessonId) {
        return toLessonDTO(getLesson(lessonId));
    }

    @Transactional(readOnly = true)
    public List<LessonProgressDTO> getLessonsWithProgress(Long enrollmentId) {
        UserTraining enrollment = userTrainingRepository.findById(enrollmentId)
                .orElseThrow(() -> new RuntimeException("Enrollment not found"));

        List<Lesson> lessons = lessonRepository.findByTrainingIdOrderBySequenceOrderAsc(enrollment.getTraining().getId());
        return lessons.stream()
                .map(lesson -> toLessonProgressDTO(enrollmentId, lesson))
                .collect(Collectors.toList());
    }
    
    @Autowired
    private TranscriptionService transcriptionService;

    /**
     * Update the video URL for a lesson and trigger async transcription.
     */
    public Lesson updateLessonVideo(Long lessonId, String filename) {
        System.out.println("🎬 Updating lesson " + lessonId + " with video: " + filename);
        Lesson lesson = getLesson(lessonId);
        if (lesson == null) {
            System.err.println("❌ Lesson not found for update: " + lessonId);
            return null;
        }
        
        lesson.setVideoUrl(filename);
        System.out.println("   Set videoUrl to: " + filename);
        
        Lesson savedLesson = lessonRepository.save(lesson);
        System.out.println("   ✅ Lesson saved. Verified videoUrl in DB: " + savedLesson.getVideoUrl());
        
        // Also update the parent Training entity with the video URL for consistency
        try {
            Training training = savedLesson.getTraining();
            if (training != null) {
                training.setVideoUrl(filename);
                trainingRepository.save(training);
                System.out.println("   ✅ Training entity updated with video URL: " + filename);
            } else {
                System.out.println("   ⚠️ No training associated with this lesson");
            }
        } catch (Exception e) {
            System.err.println("   ⚠️ Error updating training video: " + e.getMessage());
        }

        // Trigger async transcription
        try {
            String uploadsPath = System.getProperty("user.dir") + java.io.File.separator + "uploads" + java.io.File.separator + "videos";
            java.io.File videoFile = java.nio.file.Paths.get(uploadsPath, filename).toFile();
            
            if (videoFile.exists()) {
                System.out.println("   Video file exists, triggering transcription...");
                transcriptionService.transcribeVideo(videoFile).thenAccept(transcript -> {
                    if (transcript != null && !transcript.startsWith("Transcription disabled")) {
                        // Reload lesson to avoid optimistic locking issues or stale data
                        lessonRepository.findById(lessonId).ifPresent(l -> {
                            l.setTranscript(transcript);
                            lessonRepository.save(l);
                            System.out.println("   ✅ Transcript saved for lesson " + lessonId);
                        });
                    }
                });
            } else {
                System.err.println("   ⚠️ Video file not found at: " + videoFile.getAbsolutePath());
            }
        } catch (Exception e) {
            System.err.println("Failed to trigger transcription: " + e.getMessage());
            e.printStackTrace();
        }

        return savedLesson;
    }

    /**
     * Update the document URL for a lesson.
     */
    public Lesson updateLessonDocument(Long lessonId, String filename) {
        Lesson lesson = getLesson(lessonId);
        lesson.setDocumentUrl(filename);
        return lessonRepository.save(lesson);
    }

    /**
     * Get a specific lesson.
     */
    public Lesson getLesson(Long lessonId) {
        return lessonRepository.findById(lessonId)
                .orElseThrow(() -> new RuntimeException("Lesson not found"));
    }

    /**
     * Update a lesson.
     */
    public Lesson updateLesson(Long lessonId, Lesson lessonUpdates) {
        Lesson lesson = getLesson(lessonId);
        
        if (lessonUpdates.getTitle() != null) {
            lesson.setTitle(lessonUpdates.getTitle());
        }
        if (lessonUpdates.getDescription() != null) {
            lesson.setDescription(lessonUpdates.getDescription());
        }
        if (lessonUpdates.getSequenceOrder() != null) {
            lesson.setSequenceOrder(lessonUpdates.getSequenceOrder());
        }
        if (lessonUpdates.getDuration() != null) {
            lesson.setDuration(lessonUpdates.getDuration());
        }
        if (lessonUpdates.getDurationSeconds() != null) {
            lesson.setDurationSeconds(lessonUpdates.getDurationSeconds());
        }
        if (lessonUpdates.getDocumentUrl() != null) {
            lesson.setDocumentUrl(lessonUpdates.getDocumentUrl());
        }
        if (lessonUpdates.getExternalLink() != null) {
            lesson.setExternalLink(lessonUpdates.getExternalLink());
        }
        
        return lessonRepository.save(lesson);
    }

    /**
     * Mark a lesson as completed for a user (via their enrollment/userTraining).
     */
    public UserLessonProgressDTO markLessonComplete(Long enrollmentId, Long lessonId, Integer stoppedAtSeconds) {
        UserTraining enrollment = userTrainingRepository.findById(enrollmentId)
                .orElseThrow(() -> new RuntimeException("Enrollment not found"));

        Lesson lesson = lessonRepository.findById(lessonId)
                .orElseThrow(() -> new RuntimeException("Lesson not found"));

        UserLessonProgress progress = getOrCreateProgress(enrollment, lesson);
        requireVideoWatched(lesson, progress);
        if (requiresResourcesReview(lesson) && !Boolean.TRUE.equals(progress.getResourcesCompleted())) {
            throw new RuntimeException("Please review the attached resources before completing this lesson.");
        }
        if (lesson.getQuiz() != null && !Boolean.TRUE.equals(progress.getQuizPassed())) {
            throw new RuntimeException("Please pass the quiz before completing this lesson.");
        }

        progress.setCompleted(true);
        progress.setResourcesCompleted(true);
        if (lesson.getQuiz() == null) {
            progress.setQuizPassed(true);
        }
        if (stoppedAtSeconds != null) {
            progress.setStoppedAtSeconds(stoppedAtSeconds);
        }
        progress.setCompletedAt(java.time.LocalDateTime.now());
        
        UserLessonProgress saved = userLessonProgressRepository.save(progress);

        // Update overall course progress
        updateOverallProgress(enrollment);
        
        // Check if all lessons are now complete
        boolean courseCompleted = isEnrollmentComplete(enrollmentId);

        UserTraining refreshedEnrollment = userTrainingRepository.findById(enrollmentId)
                .orElseThrow(() -> new RuntimeException("Enrollment not found"));

        return UserLessonProgressDTO.builder()
                .id(saved.getId())
                .userTrainingId(refreshedEnrollment.getId())
                .lessonId(lesson.getId())
                .completed(saved.getCompleted())
                .stoppedAtSeconds(saved.getStoppedAtSeconds())
                .updatedAt(saved.getUpdatedAt())
                .progressPercentage(refreshedEnrollment.getProgressPercentage())
                .enrollmentStatus(refreshedEnrollment.getStatus().name())
                .courseCompleted(courseCompleted)
                .build();
    }

    /**
     * Mark lesson resources as reviewed for a user enrollment.
     */
    public UserLessonProgressDTO markLessonResourcesComplete(Long enrollmentId, Long lessonId) {
        UserTraining enrollment = userTrainingRepository.findById(enrollmentId)
                .orElseThrow(() -> new RuntimeException("Enrollment not found"));

        Lesson lesson = lessonRepository.findById(lessonId)
                .orElseThrow(() -> new RuntimeException("Lesson not found"));

        UserLessonProgress progress = getOrCreateProgress(enrollment, lesson);
        requireVideoWatched(lesson, progress);
        progress.setResourcesCompleted(true);
        UserLessonProgress saved = userLessonProgressRepository.save(progress);

        return toProgressDTO(saved, enrollment, lesson);
    }

    /**
     * Record that a user passed the quiz for a lesson.
     * If the lesson has no extra resources, completion is finalized immediately.
     */
    public UserLessonProgressDTO markQuizPassed(Long enrollmentId, Long lessonId, Integer score) {
        UserTraining enrollment = userTrainingRepository.findById(enrollmentId)
                .orElseThrow(() -> new RuntimeException("Enrollment not found"));

        Lesson lesson = lessonRepository.findById(lessonId)
                .orElseThrow(() -> new RuntimeException("Lesson not found"));

        UserLessonProgress progress = getOrCreateProgress(enrollment, lesson);
        requireVideoWatched(lesson, progress);
        progress.setQuizPassed(true);
        progress.setQuizScore(score);
        UserLessonProgress saved = userLessonProgressRepository.save(progress);

        if (!requiresResourcesReview(lesson)) {
            return markLessonComplete(enrollmentId, lessonId, null);
        }

        return toProgressDTO(saved, enrollment, lesson);
    }

    /**
     * Reset videoWatched and quizPassed so user must re-watch the lesson after failing the quiz.
     */
    @Transactional
    public void resetVideoWatchedOnQuizFail(Long enrollmentId, Long lessonId) {
        UserTraining enrollment = userTrainingRepository.findById(enrollmentId)
                .orElseThrow(() -> new RuntimeException("Enrollment not found"));
        Lesson lesson = lessonRepository.findById(lessonId)
                .orElseThrow(() -> new RuntimeException("Lesson not found"));

        UserLessonProgress progress = getOrCreateProgress(enrollment, lesson);
        progress.setVideoWatched(false);
        progress.setStoppedAtSeconds(0);
        progress.setQuizPassed(false);
        userLessonProgressRepository.save(progress);
    }

    /**
     * Track video watch progress. Marks video as watched when user reaches ~95% of duration.
     */
    public UserLessonProgressDTO updateVideoProgress(Long enrollmentId, Long lessonId, Integer watchedSeconds) {
        UserTraining enrollment = userTrainingRepository.findById(enrollmentId)
                .orElseThrow(() -> new RuntimeException("Enrollment not found"));

        Lesson lesson = lessonRepository.findById(lessonId)
                .orElseThrow(() -> new RuntimeException("Lesson not found"));

        UserLessonProgress progress = getOrCreateProgress(enrollment, lesson);
        if (watchedSeconds != null && watchedSeconds > 0) {
            progress.setStoppedAtSeconds(Math.max(
                    progress.getStoppedAtSeconds() != null ? progress.getStoppedAtSeconds() : 0,
                    watchedSeconds
            ));
        }

        if (hasVideo(lesson)) {
            int requiredSeconds = lesson.getDurationSeconds() != null && lesson.getDurationSeconds() > 0
                    ? lesson.getDurationSeconds()
                    : Math.max(watchedSeconds != null ? watchedSeconds : 0, 1);
            int watched = progress.getStoppedAtSeconds() != null ? progress.getStoppedAtSeconds() : 0;
            if (watched >= Math.max(1, (int) Math.floor(requiredSeconds * 0.95))) {
                progress.setVideoWatched(true);
            }
        } else {
            progress.setVideoWatched(true);
        }

        UserLessonProgress saved = userLessonProgressRepository.save(progress);
        return toProgressDTO(saved, enrollment, lesson);
    }

    /**
     * Calculate and update the overall progress percentage for the enrollment.
     */
    private void updateOverallProgress(UserTraining enrollment) {
        List<Lesson> allLessons = lessonRepository.findByTrainingIdOrderBySequenceOrderAsc(enrollment.getTraining().getId());
        if (allLessons.isEmpty()) return;

        List<UserLessonProgress> progressList = userLessonProgressRepository.findByUserTrainingId(enrollment.getId());
        
        long completedCount = progressList.stream()
                .filter(UserLessonProgress::getCompleted)
                .count();

        double percentage = ((double) completedCount / allLessons.size()) * 100.0;
        
        // Cap at 100%
        percentage = Math.min(percentage, 100.0);
        
        enrollment.setProgressPercentage(percentage);
        
        if (percentage >= 100.0) {
            userTrainingRepository.save(enrollment);
            isEnrollmentComplete(enrollment.getId());
        } else if (percentage > 0 && enrollment.getStatus() == UserTraining.EnrollmentStatus.NOT_STARTED) {
            enrollment.setStatus(UserTraining.EnrollmentStatus.IN_PROGRESS);
            userTrainingRepository.save(enrollment);
        } else {
            userTrainingRepository.save(enrollment);
        }
    }

    public void deleteLesson(Long lessonId) {
        Lesson lesson = getLesson(lessonId);
        Training training = lesson.getTraining();

        userLessonProgressRepository.deleteByLessonId(lessonId);
        
        lessonRepository.delete(lesson);
        
        // Decr count
        if (training.getLessons() > 0) {
             training.setLessons(training.getLessons() - 1);
             trainingRepository.save(training);
        }
    }
    
    /**
     * Check if all lessons are completed for an enrollment and generate certificate
     */
    public boolean isEnrollmentComplete(Long enrollmentId) {
        UserTraining enrollment = userTrainingRepository.findById(enrollmentId)
                .orElseThrow(() -> new RuntimeException("Enrollment not found"));
        
        Training training = enrollment.getTraining();
        List<Lesson> allLessons = lessonRepository.findByTrainingIdOrderBySequenceOrderAsc(training.getId());
        
        if (allLessons.isEmpty()) {
            System.out.println("⚠️ No lessons found for training " + training.getId());
            return false;
        }
        
        List<UserLessonProgress> progressList = userLessonProgressRepository.findByUserTrainingId(enrollmentId);
        long completedCount = progressList.stream()
                .filter(UserLessonProgress::getCompleted)
                .count();

        boolean isComplete = completedCount == allLessons.size();
        if (isComplete) {
            for (Lesson lesson : allLessons) {
                UserLessonProgress progress = progressList.stream()
                        .filter(item -> item.getLesson() != null && lesson.getId().equals(item.getLesson().getId()))
                        .findFirst()
                        .orElse(null);

                if (requiresResourcesReview(lesson) && (progress == null || !Boolean.TRUE.equals(progress.getResourcesCompleted()))) {
                    isComplete = false;
                    break;
                }

                if (lesson.getQuiz() != null && (progress == null || !Boolean.TRUE.equals(progress.getQuizPassed()))) {
                    isComplete = false;
                    break;
                }
            }
        }
        
        if (isComplete) {
            System.out.println("✅ All lessons completed! Enrollment " + enrollmentId + " is 100% complete");
            
            // Update enrollment status to COMPLETED
            enrollment.setStatus(UserTraining.EnrollmentStatus.COMPLETED);
            enrollment.setProgressPercentage(100.0);
            enrollment.setCompletedAt(java.time.LocalDateTime.now());
            userTrainingRepository.save(enrollment);

            // 🎉 GENERATE CERTIFICATE AUTOMATICALLY
            try {
                certificationService.generateCertificateForCompletion(enrollmentId);
                System.out.println("✅ Certificate automatically generated for enrollment " + enrollmentId);
            } catch (Exception e) {
                System.err.println("⚠️ Failed to generate certificate: " + e.getMessage());
                // Don't fail the completion if certificate generation fails
            }
            
            System.out.println("✅ Certificate eligible for enrollment " + enrollmentId);
        }
        
        return isComplete;
    }

    private UserLessonProgress getOrCreateProgress(UserTraining enrollment, Lesson lesson) {
        return userLessonProgressRepository.findByUserTrainingIdAndLessonId(enrollment.getId(), lesson.getId())
                .orElse(UserLessonProgress.builder()
                        .userTraining(enrollment)
                        .lesson(lesson)
                        .completed(false)
                        .resourcesCompleted(false)
                        .quizPassed(false)
                        .videoWatched(false)
                        .build());
    }

    private boolean hasVideo(Lesson lesson) {
        return lesson.getVideoUrl() != null && !lesson.getVideoUrl().isBlank();
    }

    private void requireVideoWatched(Lesson lesson, UserLessonProgress progress) {
        if (hasVideo(lesson) && !Boolean.TRUE.equals(progress.getVideoWatched())) {
            throw new RuntimeException("Please watch the full lesson video before continuing.");
        }
    }

    private boolean requiresResourcesReview(Lesson lesson) {
        return (lesson.getDocumentUrl() != null && !lesson.getDocumentUrl().isBlank())
                || (lesson.getExternalLink() != null && !lesson.getExternalLink().isBlank());
    }

    private LessonProgressDTO toLessonProgressDTO(Long enrollmentId, Lesson lesson) {
        UserLessonProgress progress = userLessonProgressRepository.findByUserTrainingIdAndLessonId(enrollmentId, lesson.getId())
                .orElse(null);
        return LessonProgressDTO.builder()
                .id(lesson.getId())
                .trainingId(lesson.getTraining() != null ? lesson.getTraining().getId() : null)
                .lessonId(lesson.getId())
                .title(lesson.getTitle())
                .description(lesson.getDescription())
                .videoUrl(lesson.getVideoUrl())
                .documentUrl(lesson.getDocumentUrl())
                .externalLink(lesson.getExternalLink())
                .transcript(lesson.getTranscript())
                .duration(lesson.getDuration())
                .durationSeconds(lesson.getDurationSeconds())
                .sequenceOrder(lesson.getSequenceOrder())
                .completed(progress != null && Boolean.TRUE.equals(progress.getCompleted()))
                .resourcesCompleted(progress != null && Boolean.TRUE.equals(progress.getResourcesCompleted()))
                .quizPassed(progress != null && Boolean.TRUE.equals(progress.getQuizPassed()))
                .quizScore(progress != null ? progress.getQuizScore() : null)
                .videoWatched(progress != null && Boolean.TRUE.equals(progress.getVideoWatched()))
                .hasQuiz(lesson.getQuiz() != null)
                .quizId(lesson.getQuiz() != null ? lesson.getQuiz().getId() : null)
                .hasMandatoryResources(requiresResourcesReview(lesson))
                .quizRequired(lesson.getQuiz() != null)
                .availableToComplete(!(progress != null && Boolean.TRUE.equals(progress.getCompleted()))
                        && (progress == null || !hasVideo(lesson) || Boolean.TRUE.equals(progress.getVideoWatched()))
                        && (!requiresResourcesReview(lesson) || (progress != null && Boolean.TRUE.equals(progress.getResourcesCompleted())))
                        && (lesson.getQuiz() == null || (progress != null && Boolean.TRUE.equals(progress.getQuizPassed()))))
                .build();
    }

    private LessonDTO toLessonDTO(Lesson lesson) {
        if (lesson == null) {
            return null;
        }

        return LessonDTO.builder()
                .id(lesson.getId())
                .trainingId(lesson.getTraining() != null ? lesson.getTraining().getId() : null)
                .title(lesson.getTitle())
                .description(lesson.getDescription())
                .videoUrl(lesson.getVideoUrl())
                .documentUrl(lesson.getDocumentUrl())
                .externalLink(lesson.getExternalLink())
                .transcript(lesson.getTranscript())
                .duration(lesson.getDuration())
                .durationSeconds(lesson.getDurationSeconds())
                .sequenceOrder(lesson.getSequenceOrder())
                .quizId(lesson.getQuiz() != null ? lesson.getQuiz().getId() : null)
                .hasQuiz(lesson.getQuiz() != null)
                .build();
    }

    private UserLessonProgressDTO toProgressDTO(UserLessonProgress progress, UserTraining enrollment, Lesson lesson) {
        return UserLessonProgressDTO.builder()
                .id(progress.getId())
                .userTrainingId(enrollment.getId())
                .lessonId(lesson.getId())
                .completed(progress.getCompleted())
                .resourcesCompleted(progress.getResourcesCompleted())
                .quizPassed(progress.getQuizPassed())
                .quizScore(progress.getQuizScore())
                .stoppedAtSeconds(progress.getStoppedAtSeconds())
                .videoWatched(progress.getVideoWatched())
                .completedAt(progress.getCompletedAt())
                .updatedAt(progress.getUpdatedAt())
                .progressPercentage(enrollment.getProgressPercentage())
                .enrollmentStatus(enrollment.getStatus().name())
                .courseCompleted(false)
                .build();
    }
}
