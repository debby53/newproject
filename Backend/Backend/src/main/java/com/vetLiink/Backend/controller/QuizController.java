package com.vetLiink.Backend.controller;

import java.util.List;
import java.util.Map;
import java.util.HashMap;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.CrossOrigin;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.vetLiink.Backend.dto.QuizDTO;
import com.vetLiink.Backend.dto.UserLessonProgressDTO;
import com.vetLiink.Backend.service.LessonService;
import com.vetLiink.Backend.entity.Quiz;
import com.vetLiink.Backend.service.QuizService;

@RestController
@RequestMapping("/api/lessons/{lessonId}/quiz")
@CrossOrigin(origins = "*") // Allow all for dev
public class QuizController {

    @Autowired
    private QuizService quizService;

    @Autowired
    private LessonService lessonService;

    @GetMapping
    public ResponseEntity<QuizDTO> getQuiz(@PathVariable Long lessonId) {
        QuizDTO quiz = quizService.getQuizByLesson(lessonId);
        if (quiz == null) {
            return ResponseEntity.notFound().build();
        }
        return ResponseEntity.ok(quiz);
    }

    @PostMapping
    public ResponseEntity<QuizDTO> createOrUpdateQuiz(@PathVariable Long lessonId, @RequestBody Quiz quiz) {
        return ResponseEntity.ok(quizService.createOrUpdateQuiz(lessonId, quiz));
    }

    @PutMapping("/{quizId}")
    public ResponseEntity<QuizDTO> updateQuiz(@PathVariable Long lessonId, @PathVariable Long quizId, @RequestBody Quiz quiz) {
        try {
            return ResponseEntity.ok(quizService.updateQuiz(quizId, quiz));
        } catch (Exception e) {
            return ResponseEntity.badRequest().build();
        }
    }

    @DeleteMapping("/{quizId}")
    public ResponseEntity<String> deleteQuiz(@PathVariable Long lessonId, @PathVariable Long quizId) {
        try {
            quizService.deleteQuiz(quizId);
            return ResponseEntity.ok("Quiz deleted successfully");
        } catch (Exception e) {
            return ResponseEntity.notFound().build();
        }
    }

    @PostMapping("/submit")
    public ResponseEntity<?> submitQuiz(@PathVariable Long lessonId, @RequestBody Map<String, Object> payload) {
        try {
            Long quizId = Long.valueOf(payload.get("quizId").toString());
            Long enrollmentId = Long.valueOf(payload.get("enrollmentId").toString());
            Object answersObj = payload.get("answers");
            List<Integer> answers = new java.util.ArrayList<>();
            if (answersObj instanceof List<?>) {
                for (Object o : (List<?>) answersObj) {
                    if (o instanceof Integer) {
                        answers.add((Integer) o);
                    } else if (o instanceof Number) {
                        answers.add(((Number) o).intValue());
                    } else if (o != null) {
                        try {
                            answers.add(Integer.parseInt(o.toString()));
                        } catch (Exception ex) {
                            // skip invalid
                        }
                    }
                }
            }

            int earnedMarks = quizService.calculateEarnedMarks(quizId, answers);
            int totalMarks  = quizService.calculateTotalMarks(quizId);
            int percentage  = totalMarks > 0 ? (int) Math.round((double) earnedMarks / totalMarks * 100) : 100;
            int passingScore = quizService.getPassingScore(quizId);
            boolean passed = percentage >= passingScore;

            Map<String, Object> response = new HashMap<>();
            response.put("passed", passed);
            response.put("score", percentage);          // kept for backward compat
            response.put("earnedMarks", earnedMarks);
            response.put("totalMarks", totalMarks);
            response.put("percentage", percentage);
            response.put("passingScore", passingScore);
            response.put("message", passed ? "Congratulations! You passed." : "You did not achieve the passing score. Please try again.");
            response.put("lessonCompleted", false);

            // If quiz passed, record quiz completion and automatically complete the lesson
            // when there are no extra resources left to review.
            if (passed && enrollmentId != null) {
                try {
                    UserLessonProgressDTO progress = quizService.markLessonCompleteAfterQuiz(enrollmentId, lessonId, percentage);
                    response.put("lessonCompleted", progress != null && Boolean.TRUE.equals(progress.getCompleted()));
                    response.put("resourcesCompleted", progress != null && Boolean.TRUE.equals(progress.getResourcesCompleted()));
                    response.put("quizPassed", progress != null && Boolean.TRUE.equals(progress.getQuizPassed()));
                    System.out.println("✅ Quiz passed and lesson progress updated for enrollment: " + enrollmentId);
                } catch (Exception e) {
                    System.err.println("⚠️ Could not mark lesson complete: " + e.getMessage());
                    e.printStackTrace();
                    response.put("lessonCompleted", false);
                }
            } else if (!passed && enrollmentId != null) {
                // Quiz failed — reset videoWatched so user must re-watch the lesson before retrying
                try {
                    lessonService.resetVideoWatchedOnQuizFail(enrollmentId, lessonId);
                    response.put("mustRetakeLesson", true);
                    System.out.println("⚠️ Quiz failed for enrollment " + enrollmentId + " – video watch reset.");
                } catch (Exception e) {
                    System.err.println("⚠️ Could not reset video progress: " + e.getMessage());
                    response.put("mustRetakeLesson", false);
                }
            }

            System.out.println("📤 Returning quiz response: passed=" + passed + ", lessonCompleted=" + response.get("lessonCompleted"));
            return ResponseEntity.ok()
                .header("Content-Type", "application/json")
                .body(response);
        } catch (Exception e) {
            System.err.println("❌ Quiz submission error: " + e.getMessage());
            e.printStackTrace();
            Map<String, Object> error = new HashMap<>();
            error.put("passed", false);
            error.put("message", "Invalid submission: " + e.getMessage());
            error.put("lessonCompleted", false);
            return ResponseEntity
                .badRequest()
                .header("Content-Type", "application/json")
                .body(error);
        }
    }
}
