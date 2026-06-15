import { useEffect, useState } from "react";
import { Plus, Trash2, Save, X } from "lucide-react";
import { toast } from "sonner";
import { quizAPI } from "@/lib/apiService";
import { CustomAlert } from "@/components/CustomAlert";

interface QuizBuilderProps {
  lessonId: number;
  onClose: () => void;
}

interface Question {
  id?: number;
  questionText: string;
  options: string[];
  correctAnswerIndex: number;
}

interface QuizState {
  id?: number;
  passingScore: number;
  questions: Question[];
}

const emptyQuestion = (): Question => ({
  questionText: "",
  options: ["", "", "", ""],
  correctAnswerIndex: 0,
});

export default function QuizBuilder({ lessonId, onClose }: QuizBuilderProps) {
  const [quizId, setQuizId] = useState<number | null>(null);
  const [passingScore, setPassingScore] = useState(70);
  const [questions, setQuestions] = useState<Question[]>([emptyQuestion()]);
  const [isSaving, setIsSaving] = useState(false);
  const [isDeleting, setIsDeleting] = useState(false);
  const [loading, setLoading] = useState(true);
  const [deleteConfirmOpen, setDeleteConfirmOpen] = useState(false);

  useEffect(() => {
    loadExistingQuiz();
  }, [lessonId]);

  const loadExistingQuiz = async () => {
    setLoading(true);
    try {
      const quiz = await quizAPI.getQuiz(lessonId);
      if (quiz) {
        setQuizId(quiz.id ?? null);
        setPassingScore(quiz.passingScore ?? 70);
        if (quiz.questions && quiz.questions.length > 0) {
          setQuestions(
            quiz.questions.map((question: any) => ({
              id: question.id,
              questionText: question.questionText ?? "",
              options: Array.isArray(question.options) ? question.options : ["", "", "", ""],
              correctAnswerIndex: question.correctAnswerIndex ?? 0,
            })),
          );
        } else {
          setQuestions([emptyQuestion()]);
        }
      } else {
        setQuizId(null);
        setPassingScore(70);
        setQuestions([emptyQuestion()]);
      }
    } catch (err) {
      console.warn("No existing quiz found or failed to load");
      setQuizId(null);
      setPassingScore(70);
      setQuestions([emptyQuestion()]);
    } finally {
      setLoading(false);
    }
  };

  const addQuestion = () => {
    setQuestions((current) => [...current, emptyQuestion()]);
  };

  const removeQuestion = (index: number) => {
    setQuestions((current) => {
      if (current.length <= 1) {
        return [emptyQuestion()];
      }

      const next = [...current];
      next.splice(index, 1);
      return next;
    });
  };

  const updateQuestion = (index: number, field: keyof Question, value: any) => {
    setQuestions((current) =>
      current.map((question, questionIndex) =>
        questionIndex === index ? { ...question, [field]: value } : question,
      ),
    );
  };

  const updateOption = (qIndex: number, oIndex: number, value: string) => {
    setQuestions((current) =>
      current.map((question, questionIndex) => {
        if (questionIndex !== qIndex) return question;

        const nextOptions = [...question.options];
        nextOptions[oIndex] = value;
        return { ...question, options: nextOptions };
      }),
    );
  };

  const validateQuestions = () => {
    for (let i = 0; i < questions.length; i++) {
      if (!questions[i].questionText.trim()) {
        toast.error(`Question ${i + 1} is missing text`);
        return false;
      }

      if (questions[i].options.some((opt) => !opt.trim())) {
        toast.error(`Question ${i + 1} has empty options`);
        return false;
      }
    }

    return true;
  };

  const handleSave = async () => {
    if (!validateQuestions()) return;

    setIsSaving(true);
    try {
      const payload = {
        passingScore,
        questions: questions.map((question) => ({
          id: question.id,
          questionText: question.questionText,
          options: question.options,
          correctAnswerIndex: question.correctAnswerIndex,
        })),
      };

      let response: QuizState;
      if (quizId) {
        response = await quizAPI.updateQuiz(lessonId, quizId, payload);
      } else {
        response = await quizAPI.createQuiz(lessonId, payload);
      }

      setQuizId(response?.id ?? quizId);
      toast.success("Quiz saved successfully!");
      onClose();
    } catch (err) {
      console.error(err);
      toast.error("Failed to save quiz");
    } finally {
      setIsSaving(false);
    }
  };

  const handleDeleteQuiz = async () => {
    if (!quizId) return;
    setDeleteConfirmOpen(true);
  };

  const confirmDeleteQuiz = async () => {
    if (!quizId) return;

    setIsDeleting(true);
    try {
      await quizAPI.deleteQuiz(lessonId, quizId);
      toast.success("Quiz deleted successfully");
      setQuizId(null);
      setQuestions([emptyQuestion()]);
      setPassingScore(70);
      onClose();
    } catch (err) {
      console.error(err);
      toast.error("Failed to delete quiz");
    } finally {
      setIsDeleting(false);
      setDeleteConfirmOpen(false);
    }
  };

  if (loading) {
    return (
      <div className="fixed inset-0 z-50 bg-black/60 flex items-center justify-center p-4">
        <div className="w-full max-w-3xl rounded-2xl bg-white p-8 shadow-2xl">
          <div className="flex items-center justify-center gap-3 text-muted-foreground">
            <div className="h-6 w-6 animate-spin rounded-full border-2 border-primary border-t-transparent" />
            Loading quiz data...
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="fixed inset-0 z-50 bg-black/60 flex items-center justify-center p-4" onClick={onClose}>
      <div
        className="w-full max-w-4xl max-h-[90vh] overflow-y-auto rounded-2xl bg-white shadow-2xl"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="flex justify-between items-center gap-4 border-b px-6 py-5">
          <div>
            <h2 className="text-2xl font-bold">Build Quiz</h2>
            <p className="text-sm text-muted-foreground mt-1">
              {quizId ? "Editing an existing quiz" : "Create a quiz for this lesson"}
            </p>
          </div>
          <button onClick={onClose} className="p-2 hover:bg-gray-100 rounded-full">
            <X className="h-6 w-6" />
          </button>
        </div>

        <div className="space-y-6 px-6 py-6">
          <div className="flex items-center gap-4">
            <label className="font-medium">Passing Score (%):</label>
            <input
              type="number"
              value={passingScore}
              onChange={(e) => setPassingScore(Number(e.target.value))}
              className="border rounded p-2 w-20"
              min="0"
              max="100"
            />
          </div>

          {questions.map((q, qIdx) => (
            <div key={q.id ?? qIdx} className="border rounded-lg p-4 bg-gray-50 relative">
              <button
                onClick={() => removeQuestion(qIdx)}
                className="absolute top-4 right-4 text-red-500 hover:text-red-700"
              >
                <Trash2 className="h-5 w-5" />
              </button>

              <div className="mb-4 pr-8">
                <label className="block text-sm font-medium mb-1">Question {qIdx + 1}</label>
                <input
                  className="w-full border rounded p-2"
                  placeholder="Enter question text..."
                  value={q.questionText}
                  onChange={(e) => updateQuestion(qIdx, "questionText", e.target.value)}
                />
              </div>

              <div className="space-y-2">
                <label className="block text-sm font-medium mb-1">
                  Options (Select the correct answer)
                </label>
                {q.options.map((opt, oIdx) => (
                  <div key={oIdx} className="flex items-center gap-3">
                    <input
                      type="radio"
                      name={`correct-${qIdx}`}
                      checked={q.correctAnswerIndex === oIdx}
                      onChange={() => updateQuestion(qIdx, "correctAnswerIndex", oIdx)}
                      className="h-4 w-4 text-primary"
                    />
                    <input
                      className="flex-1 border rounded p-2 text-sm"
                      placeholder={`Option ${oIdx + 1}`}
                      value={opt}
                      onChange={(e) => updateOption(qIdx, oIdx, e.target.value)}
                    />
                  </div>
                ))}
              </div>
            </div>
          ))}

          <button
            onClick={addQuestion}
            className="w-full py-3 border-2 border-dashed border-gray-300 rounded-lg text-gray-500 hover:text-primary hover:border-primary transition-colors flex items-center justify-center gap-2"
          >
            <Plus className="h-5 w-5" />
            Add Question
          </button>
        </div>

        <div className="flex justify-between gap-3 border-t px-6 py-4">
          <div className="flex gap-3">
            <button
              onClick={onClose}
              className="px-6 py-2 border rounded-lg hover:bg-gray-50"
            >
              Cancel
            </button>
            {quizId && (
              <button
                onClick={handleDeleteQuiz}
                disabled={isDeleting}
                className="px-6 py-2 border border-red-200 text-red-600 rounded-lg hover:bg-red-50 disabled:opacity-60"
              >
                {isDeleting ? "Deleting..." : "Delete Quiz"}
              </button>
            )}
          </div>
          <button
            onClick={handleSave}
            disabled={isSaving}
            className="px-6 py-2 bg-primary text-white rounded-lg hover:bg-primary/90 flex items-center gap-2"
          >
            {isSaving ? (
              <div className="animate-spin h-4 w-4 border-2 border-white rounded-full border-t-transparent" />
            ) : (
              <Save className="h-4 w-4" />
            )}
            {quizId ? "Update Quiz" : "Save Quiz"}
          </button>
        </div>
      </div>

      <CustomAlert
        open={deleteConfirmOpen}
        onOpenChange={setDeleteConfirmOpen}
        title="Delete Quiz"
        description="This will permanently remove the quiz, its questions, and all quiz progress for this lesson."
        icon={Trash2}
        iconColor="text-red-600"
        actionLabel={isDeleting ? "Deleting..." : "Delete Quiz"}
        actionColor="bg-red-600 hover:bg-red-700"
        onAction={confirmDeleteQuiz}
        cancelLabel="Cancel"
        showCancel={true}
      />
    </div>
  );
}
