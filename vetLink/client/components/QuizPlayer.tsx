import { useState, useEffect } from "react";
import { Award, X, Lock, CheckCircle, XCircle, AlertTriangle } from "lucide-react";
import { toast } from "sonner";
import { quizAPI } from "@/lib/apiService";

interface QuizPlayerProps {
    lessonId: number;
    enrollmentId?: number;
    onPass: () => void;
    onFail: () => void;
    onCancel: () => void;
}

interface Question {
    id: number;
    questionText: string;
    options: string[];
    marks: number;
}

interface Quiz {
    id: number;
    passingScore: number;
    questions: Question[];
    totalMarks: number;
}

interface QuizResult {
    passed: boolean;
    earnedMarks: number;
    totalMarks: number;
    percentage: number;
    passingScore: number;
    message: string;
    mustRetakeLesson?: boolean;
}

const OPTION_LABELS = ["A", "B", "C", "D", "E"];

export default function QuizPlayer({ lessonId, enrollmentId, onPass, onFail, onCancel }: QuizPlayerProps) {
    const [quiz, setQuiz] = useState<Quiz | null>(null);
    const [loading, setLoading] = useState(true);
    const [answers, setAnswers] = useState<number[]>([]);
    const [result, setResult] = useState<QuizResult | null>(null);
    const [submitting, setSubmitting] = useState(false);

    useEffect(() => {
        loadQuiz();
    }, [lessonId]);

    const loadQuiz = async () => {
        setLoading(true);
        setQuiz(null);
        setResult(null);
        try {
            const data = await quizAPI.getQuiz(lessonId);
            if (data) {
                // Ensure every question has a marks value
                const enriched = {
                    ...data,
                    questions: (data.questions || []).map((q: any) => ({
                        ...q,
                        marks: q.marks ?? 5,
                    })),
                    totalMarks: data.totalMarks ?? (data.questions || []).reduce((s: number, q: any) => s + (q.marks ?? 5), 0),
                };
                setQuiz(enriched);
                setAnswers(new Array(enriched.questions.length).fill(-1));
            }
        } catch (err) {
            console.error("Failed to load quiz", err);
            toast.error("Could not load quiz.");
        } finally {
            setLoading(false);
        }
    };

    const handleOptionSelect = (qIndex: number, optionIndex: number) => {
        if (result) return; // locked after submission
        const updated = [...answers];
        updated[qIndex] = optionIndex;
        setAnswers(updated);
    };

    const allAnswered = answers.length > 0 && answers.every((a) => a !== -1);

    const handleSubmit = async () => {
        if (!allAnswered) {
            toast.error("Please answer all questions before submitting.");
            return;
        }
        if (!quiz) return;

        setSubmitting(true);
        try {
            const res = await quizAPI.submitQuiz(lessonId, quiz.id, answers, enrollmentId);

            // Normalise — backend always returns earnedMarks/totalMarks/percentage
            const earnedMarks = res.earnedMarks ?? 0;
            const totalMarks  = res.totalMarks  ?? quiz.totalMarks ?? quiz.questions.length * 5;
            const percentage  = res.percentage  ?? res.score ?? 0;
            const passingScore = res.passingScore ?? quiz.passingScore ?? 70;

            setResult({
                passed:       Boolean(res.passed),
                earnedMarks,
                totalMarks,
                percentage,
                passingScore,
                message:      res.message ?? "",
                mustRetakeLesson: res.mustRetakeLesson,
            });
        } catch (err) {
            console.error("Quiz submission error:", err);
            if (err instanceof Error) {
                toast.error(err.message);
            } else {
                toast.error("Failed to submit quiz.");
            }
        } finally {
            setSubmitting(false);
        }
    };

    // ─── Loading ─────────────────────────────────────────────────────────────
    if (loading) {
        return (
            <div className="bg-white rounded-2xl shadow-2xl p-12 text-center w-full max-w-2xl mx-auto">
                <div className="animate-spin rounded-full h-10 w-10 border-b-2 border-primary mx-auto mb-4" />
                <p className="text-gray-500">Loading Quiz…</p>
            </div>
        );
    }

    // ─── No quiz ─────────────────────────────────────────────────────────────
    if (!quiz) {
        return (
            <div className="bg-white rounded-2xl shadow-2xl p-8 text-center w-full max-w-lg mx-auto">
                <p className="text-gray-500 mb-4">No quiz available for this lesson.</p>
                <button onClick={onPass} className="px-5 py-2 bg-primary text-white rounded-lg hover:bg-primary/90">
                    Skip to completion
                </button>
            </div>
        );
    }

    // ─── Result dialog ────────────────────────────────────────────────────────
    if (result) {
        const { passed, earnedMarks, totalMarks, percentage, passingScore } = result;
        return (
            <div className="bg-white rounded-2xl shadow-2xl w-full max-w-md mx-auto overflow-hidden">
                {/* coloured header */}
                <div className={`px-8 py-7 text-center ${passed ? "bg-green-600" : "bg-red-600"}`}>
                    <div className="w-16 h-16 rounded-full flex items-center justify-center mx-auto mb-4
                        bg-white/20">
                        {passed
                            ? <Award className="w-9 h-9 text-white" />
                            : <Lock  className="w-9 h-9 text-white" />}
                    </div>
                    <h2 className="text-2xl font-bold text-white">Quiz Result</h2>
                    <p className="text-white/80 text-sm mt-1">
                        Passing score: {passingScore}%
                    </p>
                </div>

                {/* score card */}
                <div className="px-8 py-6 space-y-4">
                    <div className="flex justify-between items-center bg-gray-50 rounded-xl px-5 py-4">
                        <div className="text-center flex-1">
                            <p className="text-xs uppercase tracking-wide text-gray-400 mb-1">Score</p>
                            <p className="text-3xl font-bold text-gray-900">
                                {earnedMarks}<span className="text-lg text-gray-400">/{totalMarks}</span>
                            </p>
                        </div>
                        <div className="w-px h-12 bg-gray-200 mx-4" />
                        <div className="text-center flex-1">
                            <p className="text-xs uppercase tracking-wide text-gray-400 mb-1">Percentage</p>
                            <p className={`text-3xl font-bold ${passed ? "text-green-600" : "text-red-600"}`}>
                                {percentage}%
                            </p>
                        </div>
                    </div>

                    {/* Status badge */}
                    <div className={`flex items-center justify-center gap-2 py-3 rounded-xl font-bold text-lg
                        ${passed ? "bg-green-50 text-green-700 border border-green-200" : "bg-red-50 text-red-700 border border-red-200"}`}>
                        {passed
                            ? <><CheckCircle className="w-6 h-6" /> PASSED</>
                            : <><XCircle    className="w-6 h-6" /> FAILED</>}
                    </div>

                    {/* Message */}
                    {passed ? (
                        <p className="text-center text-gray-600 text-sm">
                            Congratulations! You may proceed to the next course module.
                        </p>
                    ) : (
                        <div className="bg-amber-50 border border-amber-200 rounded-xl p-4 space-y-2">
                            <div className="flex items-start gap-2 text-amber-800 text-sm">
                                <AlertTriangle className="w-4 h-4 mt-0.5 shrink-0" />
                                <span className="font-semibold">You must rewatch the course video completely before retaking this quiz.</span>
                            </div>
                            <p className="text-amber-700 text-xs pl-6">
                                Quiz access has been locked until video completion reaches 100%.
                            </p>
                        </div>
                    )}

                    {/* Action button */}
                    {passed ? (
                        <button
                            onClick={onPass}
                            className="w-full py-3 bg-green-600 hover:bg-green-700 text-white font-semibold rounded-xl transition-all"
                        >
                            Continue to Next Lesson
                        </button>
                    ) : (
                        <button
                            onClick={onFail}
                            className="w-full py-3 bg-gray-700 hover:bg-gray-800 text-white font-semibold rounded-xl transition-all"
                        >
                            Close &amp; Re-watch Video
                        </button>
                    )}
                </div>
            </div>
        );
    }

    // ─── Quiz questions ───────────────────────────────────────────────────────
    const totalMarksDisplay = quiz.totalMarks || quiz.questions.reduce((s, q) => s + (q.marks || 5), 0);

    return (
        <div className="bg-white rounded-2xl shadow-2xl w-full max-w-2xl mx-auto flex flex-col max-h-[90vh]">
            {/* Header */}
            <div className="flex items-start justify-between px-6 py-5 border-b shrink-0">
                <div>
                    <h2 className="text-xl font-bold text-gray-900">Lesson Quiz</h2>
                    <p className="text-sm text-gray-500 mt-0.5">
                        Total Marks: {totalMarksDisplay} &nbsp;·&nbsp; Passing Score: {quiz.passingScore ?? 70}%
                    </p>
                </div>
                <button onClick={onCancel} className="text-gray-400 hover:text-gray-600 p-1">
                    <X className="h-5 w-5" />
                </button>
            </div>

            {/* Questions — scrollable */}
            <div className="overflow-y-auto flex-1 px-6 py-5 space-y-8">
                {quiz.questions.map((q, qIdx) => (
                    <div key={q.id || qIdx}>
                        {/* Question text + marks badge */}
                        <div className="flex items-start justify-between gap-3 mb-3">
                            <h3 className="font-semibold text-gray-900 leading-snug">
                                Question {qIdx + 1}.&nbsp;{q.questionText}
                            </h3>
                            <span className="shrink-0 text-xs font-medium bg-primary/10 text-primary px-2.5 py-1 rounded-full">
                                {q.marks ?? 5} {(q.marks ?? 5) === 1 ? "Mark" : "Marks"}
                            </span>
                        </div>

                        {/* Options */}
                        <div className="space-y-2 pl-1">
                            {q.options.map((opt, oIdx) => {
                                const selected = answers[qIdx] === oIdx;
                                return (
                                    <label
                                        key={oIdx}
                                        onClick={() => handleOptionSelect(qIdx, oIdx)}
                                        className={`flex items-center gap-3 px-4 py-3 rounded-xl border cursor-pointer transition-all
                                            ${selected
                                                ? "border-primary bg-primary/5 ring-1 ring-primary"
                                                : "border-gray-200 hover:border-gray-300 hover:bg-gray-50"}`}
                                    >
                                        <span className={`w-7 h-7 rounded-full border-2 flex items-center justify-center text-xs font-bold shrink-0
                                            ${selected ? "border-primary bg-primary text-white" : "border-gray-300 text-gray-500"}`}>
                                            {OPTION_LABELS[oIdx] ?? oIdx + 1}
                                        </span>
                                        <input
                                            type="radio"
                                            name={`q-${qIdx}`}
                                            checked={selected}
                                            onChange={() => handleOptionSelect(qIdx, oIdx)}
                                            className="hidden"
                                        />
                                        <span className="text-gray-700 text-sm">{opt}</span>
                                    </label>
                                );
                            })}
                        </div>
                    </div>
                ))}
            </div>

            {/* Footer */}
            <div className="px-6 py-4 border-t flex items-center justify-between gap-3 shrink-0 bg-gray-50 rounded-b-2xl">
                <span className="text-sm text-gray-500">
                    {answers.filter((a) => a !== -1).length} / {quiz.questions.length} answered
                </span>
                <div className="flex gap-3">
                    <button
                        onClick={onCancel}
                        className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-200 rounded-lg transition-all"
                    >
                        Cancel
                    </button>
                    <button
                        onClick={handleSubmit}
                        disabled={submitting || !allAnswered}
                        className="px-6 py-2 bg-primary text-white text-sm font-semibold rounded-lg hover:bg-primary/90
                            disabled:opacity-50 disabled:cursor-not-allowed transition-all"
                    >
                        {submitting ? "Submitting…" : "Submit Answers"}
                    </button>
                </div>
            </div>
        </div>
    );
}
