import { useEffect, useMemo, useState } from "react";
import { useNavigate, useParams } from "react-router-dom";
import SidebarLayout from "@/components/SidebarLayout";
import {
  Play,
  CheckCircle,
  ChevronLeft,
  MessageSquare,
  BookOpen,
  FileText,
  Link as LinkIcon,
  ClipboardCheck,
  Eye,
} from "lucide-react";
import { trainingAPI, userTrainingAPI } from "@/lib/apiService";
import { API_BASE } from "@/lib/apiConfig";
import { toast } from "sonner";
import QuizPlayer from "@/components/QuizPlayer";

interface LessonProgress {
  id: number;
  lessonId: number;
  title: string;
  description?: string;
  videoUrl?: string;
  documentUrl?: string;
  externalLink?: string;
  transcript?: string;
  duration?: string;
  sequenceOrder?: number;
  completed?: boolean;
  resourcesCompleted?: boolean;
  quizPassed?: boolean;
  quizScore?: number;
  hasQuiz?: boolean;
  quizId?: number;
  hasMandatoryResources?: boolean;
  availableToComplete?: boolean;
}

export default function LearnCourse() {
  const { trainingId, enrollmentId } = useParams();
  const navigate = useNavigate();
  const [training, setTraining] = useState<any>(null);
  const [enrollment, setEnrollment] = useState<any>(null);
  const [lessons, setLessons] = useState<LessonProgress[]>([]);
  const [currentLessonId, setCurrentLessonId] = useState<number | null>(null);
  const [isCompleting, setIsCompleting] = useState(false);
  const [isLoading, setIsLoading] = useState(false);
  const [videoError, setVideoError] = useState<string | null>(null);
  const [showQuiz, setShowQuiz] = useState(false);
  const [documentOpened, setDocumentOpened] = useState(false);
  const [linkOpened, setLinkOpened] = useState(false);

  const activeLesson = useMemo(
    () => lessons.find((lesson) => lesson.lessonId === currentLessonId) || lessons[0] || null,
    [lessons, currentLessonId],
  );

  const hasQuiz = !!activeLesson?.hasQuiz;
  const hasMandatoryResources = !!activeLesson?.hasMandatoryResources;
  const resourcesReady =
    !hasMandatoryResources ||
    Boolean(activeLesson?.resourcesCompleted) ||
    (
      (!activeLesson?.documentUrl || documentOpened) &&
      (!activeLesson?.externalLink || linkOpened)
    );

  const buildMediaUrl = (value?: string, resourceType?: "videos" | "documents"): string => {
    if (!value) return "";
    if (/^https?:\/\//i.test(value)) return value;

    const cleaned = value.replace(/^\/+/, "");
    const filename = cleaned.split("/").filter(Boolean).pop() || cleaned;
    const base = API_BASE.replace(/\/+$/, "");
    const path = cleaned.startsWith("api/") ? cleaned : `${resourceType}/${filename}`;
    const normalizedPath = base.endsWith("/api") && path.startsWith("api/") ? path.slice(4) : path;

    return `${base}/${normalizedPath}`;
  };

  const getVideoUrl = (lesson?: LessonProgress | null): string => {
    return buildMediaUrl(lesson?.videoUrl, "videos");
  };

  const getDocumentUrl = (lesson?: LessonProgress | null): string => {
    return buildMediaUrl(lesson?.documentUrl, "documents");
  };

  const refreshCourse = async (preferredLessonId?: number) => {
    const [trainingData, enrollmentData, lessonData] = await Promise.all([
      trainingAPI.getTrainingById(Number(trainingId)),
      userTrainingAPI.getEnrollmentById(Number(enrollmentId)),
      userTrainingAPI.getEnrollmentLessons(Number(enrollmentId)),
    ]);

    setTraining(trainingData);
    setEnrollment(enrollmentData);
    setLessons(lessonData || []);

    if (!lessonData || lessonData.length === 0) {
      setCurrentLessonId(null);
      return lessonData || [];
    }

    const existingPreferred =
      preferredLessonId != null
        ? lessonData.find((lesson: LessonProgress) => lesson.lessonId === preferredLessonId)
        : null;
    const firstIncomplete = lessonData.find((lesson: LessonProgress) => !lesson.completed);
    setCurrentLessonId(
      existingPreferred && !existingPreferred.completed
        ? existingPreferred.lessonId
        : firstIncomplete?.lessonId ?? lessonData[0].lessonId,
    );

    return lessonData;
  };

  const loadData = async () => {
    if (!trainingId || !enrollmentId) return;
    setIsLoading(true);
    try {
      await refreshCourse();
    } catch (err: any) {
      console.error("Failed to load course:", err);
      toast.error(err?.message || "Failed to load course");
    } finally {
      setIsLoading(false);
    }
  };

  useEffect(() => {
    loadData();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [trainingId, enrollmentId]);

  useEffect(() => {
    setDocumentOpened(Boolean(activeLesson?.resourcesCompleted));
    setLinkOpened(Boolean(activeLesson?.resourcesCompleted));
    setVideoError(null);
    setShowQuiz(false);
  }, [activeLesson?.lessonId]);

  const completeLesson = async (lessonId = activeLesson?.lessonId) => {
    if (!lessonId || !enrollmentId) return;
    setIsCompleting(true);
    try {
      await userTrainingAPI.completeLesson(Number(enrollmentId), lessonId);
      const updatedLessons = await refreshCourse(lessonId);

      const completionCheck = await userTrainingAPI.checkEnrollmentCompletion(Number(enrollmentId));
      if (completionCheck.isComplete) {
        toast.success("Congratulations! You have completed the entire course!");
        setTimeout(() => {
          navigate(`/cahw/trainings/${trainingId}/certificate/${enrollmentId}`);
        }, 1000);
        return;
      }

      const updatedCurrent = updatedLessons.find((lesson: LessonProgress) => lesson.lessonId === lessonId);
      if (updatedCurrent?.completed) {
        const nextLesson = updatedLessons.find((lesson: LessonProgress) => !lesson.completed);
        if (nextLesson && nextLesson.lessonId !== lessonId) {
          toast.success("Lesson completed! Moving to the next lesson.");
        } else {
          toast.success("Lesson completed!");
        }
      }
    } catch (err: any) {
      toast.error(err?.message || "Failed to complete lesson");
    } finally {
      setIsCompleting(false);
    }
  };

  const markResourcesComplete = async () => {
    if (!activeLesson?.lessonId || !enrollmentId) return;
    try {
      await userTrainingAPI.markLessonResourcesComplete(Number(enrollmentId), activeLesson.lessonId);
      toast.success("Resources marked as reviewed.");
      const updatedLessons = await refreshCourse(activeLesson.lessonId);
      const updatedLesson = updatedLessons.find((lesson: LessonProgress) => lesson.lessonId === activeLesson.lessonId);
      if (updatedLesson?.quizPassed || !updatedLesson?.hasQuiz) {
        await completeLesson(activeLesson.lessonId);
      }
    } catch (err: any) {
      toast.error(err?.message || "Failed to mark resources complete");
    }
  };

  const handleQuizPassed = async () => {
    if (!activeLesson?.lessonId) return;
    setShowQuiz(false);
    toast.success("Quiz passed!");
    const updatedLessons = await refreshCourse(activeLesson.lessonId);
    const updatedLesson = updatedLessons.find((lesson: LessonProgress) => lesson.lessonId === activeLesson.lessonId);

    if (!updatedLesson?.hasMandatoryResources || updatedLesson?.resourcesCompleted) {
      await completeLesson(activeLesson.lessonId);
      return;
    }

    toast.info("Now review the attached resources to finish this lesson.");
  };

  const handleLessonEnd = () => {
    if (!activeLesson) return;

    if (hasQuiz) {
      setShowQuiz(true);
      return;
    }

    if (hasMandatoryResources && !resourcesReady) {
      toast.info("Please review the attached resources before completing this lesson.");
      return;
    }

    completeLesson(activeLesson.lessonId);
  };

  const openDocument = () => {
    if (!activeLesson?.documentUrl) return;
    const url = getDocumentUrl(activeLesson);
    setDocumentOpened(true);
    window.open(url, "_blank", "noopener,noreferrer");
  };

  const openExternalLink = () => {
    if (!activeLesson?.externalLink) return;
    setLinkOpened(true);
    window.open(activeLesson.externalLink, "_blank", "noopener,noreferrer");
  };

  if (isLoading || !training) {
    return (
      <SidebarLayout>
        <div className="flex items-center justify-center p-20">
          <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-primary" />
        </div>
      </SidebarLayout>
    );
  }

  return (
    <SidebarLayout>
      <div className="flex h-[calc(100vh-64px)] overflow-hidden bg-gray-50 flex-col lg:flex-row">
        <div className="flex-1 overflow-y-auto p-4 lg:p-6">
          <div className="max-w-4xl mx-auto space-y-6">
            <div className="flex items-center gap-4">
              <button
                onClick={() => navigate("/cahw/trainings")}
                className="p-2 hover:bg-white rounded-full transition-colors"
              >
                <ChevronLeft className="h-6 w-6 text-gray-500" />
              </button>
              <div>
                <h1 className="text-xl font-bold text-gray-900">{training.title}</h1>
                <p className="text-sm text-gray-500">{activeLesson?.title}</p>
              </div>
            </div>

            <div className="bg-black rounded-xl overflow-hidden shadow-lg aspect-video relative group">
              {getVideoUrl(activeLesson) ? (
                <video
                  key={activeLesson?.lessonId}
                  src={getVideoUrl(activeLesson)}
                  className="w-full h-full"
                  controls
                  onEnded={handleLessonEnd}
                  poster={training.thumbnailUrl || "/placeholder-video.jpg"}
                  crossOrigin="anonymous"
                  onLoadStart={() => setVideoError(null)}
                  onError={(e) => {
                    const videoElement = e.target as HTMLVideoElement;
                    const errorCode = videoElement.error?.code;
                    const errorMessage = {
                      1: "Video loading aborted",
                      2: "Network error - check video URL and backend connectivity",
                      3: "Video decoding failed",
                      4: "Video format not supported by browser",
                    }[errorCode || 0] || "Unknown video error";

                    setVideoError(
                      !getVideoUrl(activeLesson)
                        ? "No video URL available for this lesson."
                        : errorMessage,
                    );
                  }}
                >
                  Your browser does not support the video tag.
                </video>
              ) : (
                <div className="w-full h-full flex items-center justify-center bg-gray-900">
                  <div className="text-center text-white">
                    <Play className="w-16 h-16 mx-auto mb-4 text-gray-500" />
                    <p className="text-lg font-semibold mb-2">No Video Available</p>
                    <p className="text-sm text-gray-400">
                      The instructor has not uploaded a video for this lesson yet.
                    </p>
                  </div>
                </div>
              )}

              {videoError && (
                <div className="absolute inset-0 flex items-center justify-center text-white bg-black/80 z-10 flex-col gap-4">
                  <p className="text-center px-4">{videoError}</p>
                </div>
              )}
            </div>

            {activeLesson && (
              <div className="space-y-6">
                <div className="flex justify-between items-start gap-4">
                  <div>
                    <h2 className="text-2xl font-bold text-gray-900 mb-2">{activeLesson.title}</h2>
                    <p className="text-gray-600 leading-relaxed">
                      {activeLesson.description || "No description available."}
                    </p>
                  </div>

                  <div className="flex flex-col gap-2">
                    {hasQuiz && (
                      <button
                        onClick={() => setShowQuiz(true)}
                        className="flex items-center gap-2 px-5 py-3 rounded-lg font-medium transition-all border border-primary text-primary bg-primary/5 hover:bg-primary/10"
                      >
                        <BookOpen className="h-4 w-4" />
                        {activeLesson.quizPassed ? "Review Quiz" : "Take Quiz"}
                      </button>
                    )}

                    {!hasQuiz && (
                      <button
                        onClick={handleLessonEnd}
                        disabled={isCompleting || (hasMandatoryResources && !resourcesReady)}
                        className={`flex items-center gap-2 px-6 py-3 rounded-lg font-medium transition-all shadow-lg ${
                          activeLesson.completed
                            ? "bg-green-500 text-white hover:bg-green-600"
                            : "bg-primary text-white hover:bg-primary/90"
                        }`}
                      >
                        {isCompleting
                          ? "Updating..."
                          : activeLesson.completed
                            ? "Completed"
                            : hasMandatoryResources && !resourcesReady
                              ? "Review Resources"
                              : "Mark Complete"}
                      </button>
                    )}
                  </div>
                </div>

                <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
                  <div className="bg-white rounded-xl border border-gray-200 p-5 shadow-sm">
                    <p className="text-xs uppercase tracking-wide text-muted-foreground">Instructor</p>
                    <p className="mt-2 font-semibold text-foreground">{training.instructorName || "Unknown"}</p>
                  </div>
                  <div className="bg-white rounded-xl border border-gray-200 p-5 shadow-sm">
                    <p className="text-xs uppercase tracking-wide text-muted-foreground">Lesson Status</p>
                    <p className="mt-2 font-semibold text-foreground">
                      {activeLesson.completed ? "Completed" : "In Progress"}
                    </p>
                  </div>
                  <div className="bg-white rounded-xl border border-gray-200 p-5 shadow-sm">
                    <p className="text-xs uppercase tracking-wide text-muted-foreground">Quiz</p>
                    <p className="mt-2 font-semibold text-foreground">
                      {hasQuiz ? (activeLesson.quizPassed ? "Passed" : "Available") : "None"}
                    </p>
                  </div>
                </div>

                <div className="bg-white rounded-xl border border-gray-200 p-6 shadow-sm space-y-5">
                  <div className="flex items-center justify-between">
                    <h3 className="font-semibold text-lg flex items-center gap-2">
                      <ClipboardCheck className="h-5 w-5 text-primary" />
                      Lesson Resources
                    </h3>
                    <span className="text-xs text-muted-foreground">
                      {activeLesson.resourcesCompleted ? "Reviewed" : "Pending"}
                    </span>
                  </div>

                  <div className="space-y-3">
                    {activeLesson.documentUrl && (
                      <button
                        onClick={openDocument}
                        className="w-full flex items-center justify-between rounded-lg border p-4 hover:bg-gray-50 transition-colors text-left"
                      >
                        <div className="flex items-center gap-3">
                          <FileText className="h-5 w-5 text-blue-600" />
                          <div>
                            <p className="font-medium text-foreground">Document</p>
                            <p className="text-xs text-muted-foreground">Open the attached file</p>
                          </div>
                        </div>
                        <Eye className="h-4 w-4 text-gray-400" />
                      </button>
                    )}

                    {activeLesson.externalLink && (
                      <button
                        onClick={openExternalLink}
                        className="w-full flex items-center justify-between rounded-lg border p-4 hover:bg-gray-50 transition-colors text-left"
                      >
                        <div className="flex items-center gap-3">
                          <LinkIcon className="h-5 w-5 text-emerald-600" />
                          <div>
                            <p className="font-medium text-foreground">Reference Link</p>
                            <p className="text-xs text-muted-foreground">Visit the external resource</p>
                          </div>
                        </div>
                        <Eye className="h-4 w-4 text-gray-400" />
                      </button>
                    )}

                    {hasMandatoryResources && (
                      <button
                        onClick={markResourcesComplete}
                        disabled={!resourcesReady || activeLesson.resourcesCompleted}
                        className="w-full inline-flex items-center justify-center gap-2 px-4 py-3 rounded-lg border border-primary text-primary bg-primary/5 hover:bg-primary/10 disabled:opacity-50 disabled:cursor-not-allowed"
                      >
                        <CheckCircle className="h-4 w-4" />
                        {activeLesson.resourcesCompleted ? "Resources Reviewed" : "Mark Resources Reviewed"}
                      </button>
                    )}
                  </div>
                </div>

                <div className="bg-white rounded-xl border border-gray-200 p-6 shadow-sm">
                  <h3 className="font-semibold text-lg mb-4 flex items-center gap-2">
                    <MessageSquare className="h-5 w-5 text-primary" />
                    Transcript / Notes
                  </h3>
                  <div className="prose max-w-none text-gray-600 bg-gray-50 p-4 rounded-lg max-h-60 overflow-y-auto">
                    {activeLesson.transcript ? (
                      <div className="whitespace-pre-wrap">{activeLesson.transcript}</div>
                    ) : (
                      <p className="italic text-gray-400">
                        Transcript is generated automatically by AI after video upload.
                      </p>
                    )}
                  </div>
                </div>
              </div>
            )}
          </div>
        </div>

        <div className="w-full lg:w-80 bg-white border-l shadow-2xl overflow-y-auto">
          <div className="p-6 border-b sticky top-0 bg-white z-10">
            <h2 className="font-bold text-lg mb-2">Course Content</h2>
            <div className="w-full bg-gray-200 rounded-full h-2 mb-2">
              <div
                className="bg-green-500 h-2 rounded-full transition-all duration-500"
                style={{ width: `${enrollment?.progressPercentage || 0}%` }}
              />
            </div>
            <p className="text-sm text-gray-500">
              {Math.round(enrollment?.progressPercentage || 0)}% Completed
            </p>
          </div>

          <div className="divide-y">
            {lessons.map((lesson) => (
              <button
                key={lesson.lessonId}
                onClick={() => setCurrentLessonId(lesson.lessonId)}
                className={`w-full p-4 flex items-start gap-3 hover:bg-gray-50 transition-colors text-left ${
                  currentLessonId === lesson.lessonId ? "bg-blue-50 border-l-4 border-blue-500" : ""
                }`}
              >
                <div className="mt-1">
                  {lesson.completed ? (
                    <CheckCircle className="h-5 w-5 text-green-500" />
                  ) : (
                    <Play className={`h-5 w-5 ${currentLessonId === lesson.lessonId ? "text-blue-500" : "text-gray-400"}`} />
                  )}
                </div>
                <div>
                  <h3 className={`font-medium ${currentLessonId === lesson.lessonId ? "text-blue-700" : "text-gray-900"}`}>
                    {lesson.title}
                  </h3>
                  <div className="mt-1 flex flex-wrap gap-2 text-xs text-gray-500">
                    {lesson.hasQuiz && <span className="rounded-full bg-amber-50 px-2 py-0.5 text-amber-700">Quiz</span>}
                    {lesson.hasMandatoryResources && <span className="rounded-full bg-blue-50 px-2 py-0.5 text-blue-700">Resources</span>}
                  </div>
                </div>
              </button>
            ))}
          </div>
        </div>
      </div>

      {showQuiz && activeLesson && (
        <div className="fixed inset-0 z-50 bg-black/80 flex items-center justify-center p-4 backdrop-blur-sm">
          <QuizPlayer
            lessonId={activeLesson.lessonId}
            enrollmentId={Number(enrollmentId)}
            onPass={handleQuizPassed}
            onCancel={() => setShowQuiz(false)}
          />
        </div>
      )}
    </SidebarLayout>
  );
}
