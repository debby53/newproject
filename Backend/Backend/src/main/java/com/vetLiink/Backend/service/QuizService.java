package com.vetLiink.Backend.service;

import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.stream.Collectors;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.vetLiink.Backend.dto.QuizDTO;
import com.vetLiink.Backend.dto.QuizQuestionDTO;
import com.vetLiink.Backend.entity.Lesson;
import com.vetLiink.Backend.entity.Quiz;
import com.vetLiink.Backend.entity.QuizQuestion;
import com.vetLiink.Backend.repository.LessonRepository;
import com.vetLiink.Backend.repository.QuizRepository;

@Service
public class QuizService {

    @Autowired
    private QuizRepository quizRepository;

    @Autowired
    private LessonRepository lessonRepository;

    @Autowired
    private LessonService lessonService;

    @Autowired
    private CertificationService certificationService;

    @Transactional
    public QuizDTO createOrUpdateQuiz(Long lessonId, Quiz quizData) {
        Lesson lesson = lessonRepository.findById(lessonId)
                .orElseThrow(() -> new RuntimeException("Lesson not found"));

        Optional<Quiz> existingQuiz = quizRepository.findByLessonId(lessonId);

        Quiz quiz;
        if (existingQuiz.isPresent()) {
            quiz = existingQuiz.get();
            // Update existing quiz (rudimentary update for now)
            quiz.setPassingScore(quizData.getPassingScore());
            quiz.getQuestions().clear();
            if (quizData.getQuestions() != null) {
                quiz.getQuestions().addAll(quizData.getQuestions());
            }
        } else {
            quiz = quizData;
            quiz.setLesson(lesson);
        }

        // Link questions to quiz
        if (quiz.getQuestions() != null) {
            for (QuizQuestion q : quiz.getQuestions()) {
                q.setQuiz(quiz);
            }
        }

        Quiz savedQuiz = quizRepository.save(quiz);
        return toDTO(savedQuiz);
    }

    @Transactional(readOnly = true)
    public QuizDTO getQuizByLesson(Long lessonId) {
        return quizRepository.findByLessonId(lessonId)
                .map(this::toDTO)
                .orElse(null);
    }

    @Transactional
    public QuizDTO updateQuiz(Long quizId, Quiz quizUpdates) {
        Quiz quiz = quizRepository.findById(quizId)
                .orElseThrow(() -> new RuntimeException("Quiz not found"));

        if (quizUpdates.getPassingScore() != null) {
            quiz.setPassingScore(quizUpdates.getPassingScore());
        }
        if (quizUpdates.getQuestions() != null) {
            quiz.getQuestions().clear();
            quiz.getQuestions().addAll(quizUpdates.getQuestions());
            for (QuizQuestion q : quiz.getQuestions()) {
                q.setQuiz(quiz);
            }
        }

        Quiz savedQuiz = quizRepository.save(quiz);
        return toDTO(savedQuiz);
    }

    @Transactional
    public void deleteQuiz(Long quizId) {
        Quiz quiz = quizRepository.findById(quizId)
                .orElseThrow(() -> new RuntimeException("Quiz not found"));
        quizRepository.delete(quiz);
    }
    
    // Simple evaluation logic
    @Transactional(readOnly = true)
    public boolean evaluateQuiz(Long quizId, List<Integer> userAnswers) {
        return calculateQuizScore(quizId, userAnswers) >= getPassingScore(quizId);
    }

    @Transactional(readOnly = true)
    public int calculateTotalMarks(Long quizId) {
        Quiz quiz = quizRepository.findById(quizId).orElseThrow(() -> new RuntimeException("Quiz not found"));
        if (quiz.getQuestions() == null) return 0;
        return quiz.getQuestions().stream()
                .mapToInt(q -> q.getMarks() != null ? q.getMarks() : 5)
                .sum();
    }

    @Transactional(readOnly = true)
    public int calculateEarnedMarks(Long quizId, List<Integer> userAnswers) {
        Quiz quiz = quizRepository.findById(quizId).orElseThrow(() -> new RuntimeException("Quiz not found"));
        if (quiz.getQuestions() == null || userAnswers == null) return 0;
        int earned = 0;
        for (int i = 0; i < quiz.getQuestions().size() && i < userAnswers.size(); i++) {
            QuizQuestion q = quiz.getQuestions().get(i);
            if (q.getCorrectAnswerIndex() != null && q.getCorrectAnswerIndex().equals(userAnswers.get(i))) {
                earned += (q.getMarks() != null ? q.getMarks() : 5);
            }
        }
        return earned;
    }

    @Transactional(readOnly = true)
    public int calculateQuizScore(Long quizId, List<Integer> userAnswers) {
        int total = calculateTotalMarks(quizId);
        if (total == 0) return 100;
        int earned = calculateEarnedMarks(quizId, userAnswers);
        return (int) Math.round((double) earned / total * 100);
    }

    @Transactional(readOnly = true)
    public int getPassingScore(Long quizId) {
        Quiz quiz = quizRepository.findById(quizId).orElseThrow(() -> new RuntimeException("Quiz not found"));
        return quiz.getPassingScore() != null ? quiz.getPassingScore() : 70;
    }
    
    /**
     * Mark lesson as complete after successful quiz submission
     */
    public com.vetLiink.Backend.dto.UserLessonProgressDTO markLessonCompleteAfterQuiz(Long enrollmentId, Long lessonId, int score) {
        com.vetLiink.Backend.dto.UserLessonProgressDTO progress = lessonService.markQuizPassed(enrollmentId, lessonId, score);
        System.out.println("✅ Quiz progress recorded for lesson " + lessonId + " on enrollment " + enrollmentId);
        
        // Check if enrollment is now complete and generate certificate if needed
        try {
            boolean isComplete = lessonService.isEnrollmentComplete(enrollmentId);
            if (isComplete) {
                System.out.println("📜 Enrollment " + enrollmentId + " is now complete. Certificate generation triggered by LessonService.");
            }
        } catch (Exception e) {
            System.err.println("⚠️ Error checking enrollment completion: " + e.getMessage());
        }

        return progress;
    }

    private QuizDTO toDTO(Quiz quiz) {
        if (quiz == null) {
            return null;
        }

        List<QuizQuestionDTO> questionDTOs = quiz.getQuestions() == null
                ? List.of()
                : quiz.getQuestions().stream()
                        .map(question -> QuizQuestionDTO.builder()
                                .id(question.getId())
                                .questionText(question.getQuestionText())
                                .options(question.getOptions() != null ? new ArrayList<>(question.getOptions()) : List.of())
                                .correctAnswerIndex(question.getCorrectAnswerIndex())
                                .marks(question.getMarks() != null ? question.getMarks() : 5)
                                .build())
                        .collect(Collectors.toList());

        int totalMarks = questionDTOs.stream()
                .mapToInt(q -> q.getMarks() != null ? q.getMarks() : 5)
                .sum();

        return QuizDTO.builder()
                .id(quiz.getId())
                .lessonId(quiz.getLesson() != null ? quiz.getLesson().getId() : null)
                .passingScore(quiz.getPassingScore())
                .questions(questionDTOs)
                .totalMarks(totalMarks)
                .build();
    }
}
