package com.vetLiink.Backend.dto;

import lombok.*;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class AdvisoryDTO {
    private Long id;
    private String category;
    private String title;
    private String content;
    private String symptoms;
    private String treatment;
    private String prevention;
    private String location;
    private Long createdById;
    private String createdByName;
    private Boolean active;
    private String createdAt;
    private String updatedAt;
}
