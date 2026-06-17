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
public class QuizQuestionDTO {
    private Long id;
    private String questionText;
    private List<String> options;
    private Integer correctAnswerIndex;
    private Integer marks;
}
