package com.vetLiink.Backend.dto;

import java.util.List;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class QuizDTO {
    private Long id;
    private Long lessonId;
    private Integer passingScore;
    private List<QuizQuestionDTO> questions;
    private Integer totalMarks;
}
