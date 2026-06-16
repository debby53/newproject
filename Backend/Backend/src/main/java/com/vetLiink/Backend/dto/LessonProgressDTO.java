package com.vetLiink.Backend.dto;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class LessonProgressDTO {
    private Long id;
    private Long trainingId;
    private Long lessonId;
    private String title;
    private String description;
    private String videoUrl;
    private String documentUrl;
    private String externalLink;
    private String transcript;
    private String duration;
    private Integer durationSeconds;
    private Integer sequenceOrder;
    private Boolean completed;
    private Boolean resourcesCompleted;
    private Boolean quizPassed;
    private Integer quizScore;
    private Boolean hasQuiz;
    private Long quizId;
    private Boolean hasMandatoryResources;
    private Boolean quizRequired;
    private Boolean availableToComplete;
    private Boolean videoWatched;
}
