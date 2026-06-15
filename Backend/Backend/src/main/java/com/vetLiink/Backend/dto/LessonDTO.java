package com.vetLiink.Backend.dto;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class LessonDTO {
    private Long id;
    private Long trainingId;
    private String title;
    private String description;
    private String videoUrl;
    private String documentUrl;
    private String externalLink;
    private String transcript;
    private String duration;
    private Integer durationSeconds;
    private Integer sequenceOrder;
    private Long quizId;
    private Boolean hasQuiz;
}
