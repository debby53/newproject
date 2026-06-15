import { useEffect, useState } from "react";
import { useNavigate, useParams, useSearchParams } from "react-router-dom";
import SidebarLayout from "@/components/SidebarLayout";
import {
  Upload,
  CheckCircle,
  Clock,
  Plus,
  Film,
  FileText,
  Trash2,
  ArrowRight,
  BookOpen,
  Eye,
  Play,
  Link as LinkIcon,
} from "lucide-react";
import { toast } from "sonner";
import { trainingAPI, userAPI } from "@/lib/apiService";
import { useAuth } from "@/lib/AuthContext";
import { API_BASE } from "@/lib/apiConfig";
import QuizBuilder from "@/components/QuizBuilder";
import { CustomAlert } from "@/components/CustomAlert";

interface LessonItem {
  id?: number;
  tempId: number;
  title: string;
  description?: string;
  duration?: string;
  file?: File;
  documentFile?: File;
  uploadProgress: number;
  sequenceOrder: number;
  status: "pending" | "uploading" | "completed" | "error" | "existing";
  videoUrl?: string;
  documentUrl?: string;
  externalLink?: string;
  quizId?: number | null;
}

interface CourseSummary {
  id: number;
  title: string;
  description?: string;
  category?: string;
  duration?: string;
  instructorName?: string;
  status?: string;
  lessons?: number;
}

const DEFAULT_COURSE_DATA = {
  title: "",
  description: "",
  category: "Disease Management",
  duration: "2 hours",
  instructor: "",
};

const categories = [
  "Disease Management",
  "Health Care",
  "Community",
  "Prevention",
  "Vaccination",
  "Nutrition",
  "Animal Behavior",
  "Emergency Response",
];

export default function VeterinarianTrainingUpload() {
  const navigate = useNavigate();
  const { user } = useAuth();
  const { trainingId } = useParams();
  const [searchParams] = useSearchParams();

  const routeTrainingId = Number(trainingId || searchParams.get("trainingId") || 0);
  const isManageMode = routeTrainingId > 0;

  const [step, setStep] = useState<1 | 2>(isManageMode ? 2 : 1);
  const [createdTrainingId, setCreatedTrainingId] = useState<number | null>(
    isManageMode ? routeTrainingId : null,
  );
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [isLoadingTraining, setIsLoadingTraining] = useState(isManageMode);
  const [courseSummary, setCourseSummary] = useState<CourseSummary | null>(null);

  const [showQuizModal, setShowQuizModal] = useState(false);
  const [activeLessonId, setActiveLessonId] = useState<number | null>(null);
  const [editingLessonId, setEditingLessonId] = useState<number | null>(null);
  const [editingLessonDraft, setEditingLessonDraft] = useState<Partial<LessonItem> | null>(null);
  const [editingLessonVideoFile, setEditingLessonVideoFile] = useState<File | null>(null);
  const [editingLessonDocumentFile, setEditingLessonDocumentFile] = useState<File | null>(null);
  const [savingLessonChanges, setSavingLessonChanges] = useState(false);
  const [lessonToDelete, setLessonToDelete] = useState<LessonItem | null>(null);
  const [isDeletingLesson, setIsDeletingLesson] = useState(false);

  const [courseData, setCourseData] = useState(DEFAULT_COURSE_DATA);
  const [lessons, setLessons] = useState<LessonItem[]>([]);

  useEffect(() => {
    if (!isManageMode || !routeTrainingId) return;

    const loadExistingCourse = async () => {
      setIsLoadingTraining(true);
      try {
        const course = await trainingAPI.getTrainingById(routeTrainingId);
        const courseLessons = await trainingAPI.getCourseLessons(routeTrainingId);
        let instructorName = course.instructorName || "";

        if (!instructorName && course.instructorId) {
          try {
            const instructor = await userAPI.getUserById(Number(course.instructorId));
            instructorName = instructor?.name || "";
          } catch (instructorErr) {
            console.warn("Failed to resolve instructor name:", instructorErr);
          }
        }

        setCourseSummary(course);
        setCreatedTrainingId(routeTrainingId);
        setCourseData({
          title: course.title || "",
          description: course.description || "",
          category: course.category || "Disease Management",
          duration: course.duration || "2 hours",
          instructor: instructorName,
        });
        setLessons(
          (courseLessons || []).map((lesson: any, index: number) => ({
            id: lesson.id,
            tempId: lesson.id || Date.now() + index,
            title: lesson.title || `Lesson ${index + 1}`,
            description: lesson.description || "",
            duration: lesson.duration || "",
            uploadProgress: 100,
            sequenceOrder: lesson.sequenceOrder || index + 1,
            status: "existing",
            videoUrl: lesson.videoUrl,
            documentUrl: lesson.documentUrl,
            externalLink: lesson.externalLink,
            quizId: lesson.quizId ?? lesson.quiz?.id ?? null,
          })),
        );
      } catch (err: any) {
        console.error("Failed to load existing training:", err);
        toast.error(err?.message || "Failed to load training");
      } finally {
        setIsLoadingTraining(false);
      }
    };

    loadExistingCourse();
  }, [isManageMode, routeTrainingId]);

  const openQuizBuilder = (lessonId: number) => {
    setActiveLessonId(lessonId);
    setShowQuizModal(true);
  };

  const buildMediaUrl = (value?: string, resourceType?: "videos" | "documents") => {
    if (!value) return "";
    if (/^https?:\/\//i.test(value)) return value;

    const cleaned = value.replace(/^\/+/, "");
    const filename = cleaned.split("/").filter(Boolean).pop() || cleaned;
    const base = API_BASE.replace(/\/+$/, "");
    const path = cleaned.startsWith("api/") ? cleaned : `${resourceType}/${filename}`;
    const normalizedPath = base.endsWith("/api") && path.startsWith("api/") ? path.slice(4) : path;

    return `${base}/${normalizedPath}`;
  };

  const openLessonResource = (value?: string, resourceType?: "videos" | "documents") => {
    const url = buildMediaUrl(value, resourceType);
    if (!url) {
      toast.error("No file available for this lesson");
      return;
    }
    window.open(url, "_blank", "noopener,noreferrer");
  };

  const closeQuizBuilder = async () => {
    setShowQuizModal(false);
    setActiveLessonId(null);
    if (courseId || routeTrainingId) {
      await loadCourseContent(courseId || routeTrainingId);
    }
  };

  const courseId = createdTrainingId;
  const existingLessonCount = lessons.filter((lesson) => lesson.status === "existing").length;

  const handleCreateOrUpdateCourse = async (e: React.FormEvent) => {
    e.preventDefault();

    if (!courseData.title || !courseData.description || !courseData.instructor) {
      toast.error("Please fill in all required fields");
      return;
    }

    setIsSubmitting(true);
    try {
      const payload = {
        title: courseData.title,
        description: courseData.description,
        category: courseData.category,
        duration: courseData.duration,
        lessons: existingLessonCount,
        instructorId: user?.id,
        instructorName: courseData.instructor,
        status: isManageMode ? courseSummary?.status || "DRAFT" : "DRAFT",
      };

      if (isManageMode && courseId) {
        const updated = await trainingAPI.updateTraining(courseId, payload);
        setCourseSummary(updated);
        toast.success("Course details updated successfully");
        setStep(2);
        return;
      }

      const res = await trainingAPI.createTraining(payload);
      setCreatedTrainingId(res.id);
      toast.success("Course draft created. Now add your lessons.");
      setStep(2);
    } catch (err: any) {
      console.error("Failed to save course", err);
      toast.error(err?.message || "Failed to save course");
    } finally {
      setIsSubmitting(false);
    }
  };

  const loadCourseContent = async (trainingIdValue: number) => {
    const [course, courseLessons] = await Promise.all([
      trainingAPI.getTrainingById(trainingIdValue),
      trainingAPI.getCourseLessons(trainingIdValue),
    ]);

    setCourseSummary(course);
    setCreatedTrainingId(trainingIdValue);
    let instructorName = course.instructorName || "";

    if (!instructorName && course.instructorId) {
      try {
        const instructor = await userAPI.getUserById(Number(course.instructorId));
        instructorName = instructor?.name || "";
      } catch (instructorErr) {
        console.warn("Failed to resolve instructor name:", instructorErr);
      }
    }

    setCourseData({
      title: course.title || "",
      description: course.description || "",
      category: course.category || "Disease Management",
      duration: course.duration || "2 hours",
      instructor: instructorName,
    });
    setLessons(
      (courseLessons || []).map((lesson: any, index: number) => ({
        id: lesson.id,
        tempId: lesson.id || Date.now() + index,
        title: lesson.title || `Lesson ${index + 1}`,
        description: lesson.description || "",
        duration: lesson.duration || "",
        uploadProgress: 100,
        sequenceOrder: lesson.sequenceOrder || index + 1,
        status: "existing",
        videoUrl: lesson.videoUrl,
        documentUrl: lesson.documentUrl,
        externalLink: lesson.externalLink,
        quizId: lesson.quizId ?? lesson.quiz?.id ?? null,
      })),
    );
  };

  const addLessonDraft = () => {
    const nextSequence = lessons.length + 1;
    setLessons((current) => [
      ...current,
      {
        tempId: Date.now(),
        title: `Lesson ${nextSequence}`,
        description: "",
        duration: "",
        uploadProgress: 0,
        sequenceOrder: nextSequence,
        status: "pending",
      },
    ]);
  };

  const removeLesson = async (lesson: LessonItem) => {
    if (lesson.status === "existing" && lesson.id) {
      setLessonToDelete(lesson);
      return;
    }

    setLessons((current) => current.filter((item) => item.tempId !== lesson.tempId));
  };

  const confirmDeleteLesson = async () => {
    if (!lessonToDelete?.id) return;

    setIsDeletingLesson(true);
    try {
      await trainingAPI.deleteLesson(lessonToDelete.id);
      toast.success("Lesson deleted successfully");
      await loadCourseContent(courseId || routeTrainingId);
    } catch (err: any) {
      console.error("Failed to delete lesson:", err);
      toast.error(err?.message || "Failed to delete lesson");
    } finally {
      setIsDeletingLesson(false);
      setLessonToDelete(null);
    }
  };

  const updateLessonTitle = (tempId: number, newTitle: string) => {
    setLessons((current) =>
      current.map((lesson) => (lesson.tempId === tempId ? { ...lesson, title: newTitle } : lesson)),
    );
  };

  const handleLessonFileSelect = (tempId: number, file: File | undefined) => {
    if (file && file.size > 200 * 1024 * 1024) {
      toast.error("File size must be under 200MB");
      return;
    }

      setLessons((current) =>
        current.map((lesson) => (lesson.tempId === tempId ? { ...lesson, file } : lesson)),
    );
  };

  const handleLessonDocumentSelect = (tempId: number, file: File | undefined) => {
    if (file && file.size > 100 * 1024 * 1024) {
      toast.error("Document size must be under 100MB");
      return;
    }

    setLessons((current) =>
      current.map((lesson) => (lesson.tempId === tempId ? { ...lesson, documentFile: file } : lesson)),
    );
  };

  const updateLessonDescription = (tempId: number, description: string) => {
    setLessons((current) =>
      current.map((lesson) => (lesson.tempId === tempId ? { ...lesson, description } : lesson)),
    );
  };

  const updateLessonDuration = (tempId: number, duration: string) => {
    setLessons((current) =>
      current.map((lesson) => (lesson.tempId === tempId ? { ...lesson, duration } : lesson)),
    );
  };

  const updateLessonLink = (tempId: number, externalLink: string) => {
    setLessons((current) =>
      current.map((lesson) => (lesson.tempId === tempId ? { ...lesson, externalLink } : lesson)),
    );
  };

  const openLessonEditor = (lesson: LessonItem) => {
    setEditingLessonId(lesson.id || lesson.tempId);
    setEditingLessonDraft({ ...lesson });
    setEditingLessonVideoFile(null);
    setEditingLessonDocumentFile(null);
  };

  const closeLessonEditor = () => {
    setEditingLessonId(null);
    setEditingLessonDraft(null);
    setEditingLessonVideoFile(null);
    setEditingLessonDocumentFile(null);
  };

  const saveLessonChanges = async () => {
    if (!editingLessonDraft || !editingLessonId) return;

    setSavingLessonChanges(true);
    try {
      const payload = {
        title: editingLessonDraft.title,
        description: editingLessonDraft.description,
        duration: editingLessonDraft.duration,
        sequenceOrder: editingLessonDraft.sequenceOrder,
        externalLink: editingLessonDraft.externalLink,
      };

      await trainingAPI.updateLesson(editingLessonId, payload);

      if (editingLessonVideoFile) {
        const fd = new FormData();
        fd.append("file", editingLessonVideoFile);
        const token = localStorage.getItem("vetlink_token");
        const response = await fetch(`${API_BASE}/lessons/${editingLessonId}/video`, {
          method: "POST",
          headers: {
            ...(token ? { Authorization: `Bearer ${token}` } : {}),
          },
          body: fd,
        });
        if (!response.ok) {
          throw new Error("Failed to upload lesson video");
        }
      }

      if (editingLessonDocumentFile) {
        await trainingAPI.uploadLessonDocument(editingLessonId, editingLessonDocumentFile);
      }

      toast.success("Lesson updated successfully");
      closeLessonEditor();
      if (courseId || routeTrainingId) {
        await loadCourseContent(courseId || routeTrainingId);
      }
    } catch (err: any) {
      console.error("Failed to save lesson changes:", err);
      toast.error(err?.message || "Failed to update lesson");
    } finally {
      setSavingLessonChanges(false);
    }
  };

  const uploadLesson = async (lesson: LessonItem, index: number) => {
    if (!courseId) {
      toast.error("Please save the course first");
      return;
    }

    const hasAnyResource = Boolean(lesson.file || lesson.documentFile || lesson.externalLink);
    if (!lesson.title || !hasAnyResource) {
      toast.error(`Please provide a title and at least one resource for Lesson ${index + 1}`);
      return;
    }

    setLessons((current) =>
      current.map((item) =>
        item.tempId === lesson.tempId ? { ...item, status: "uploading" } : item,
      ),
    );

    try {
      const token = localStorage.getItem("vetlink_token");

      const createRes = await fetch(`${API_BASE}/trainings/${courseId}/lessons`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          ...(token ? { Authorization: `Bearer ${token}` } : {}),
        },
        body: JSON.stringify({
          title: lesson.title,
          description: lesson.description || "",
          duration: lesson.duration || "",
          sequenceOrder: lesson.sequenceOrder || index + 1,
          externalLink: lesson.externalLink || "",
        }),
      });

      if (!createRes.ok) throw new Error("Failed to create lesson metadata");
      const lessonEntity = await createRes.json();

      let uploadResult: any = null;
      let documentResult: any = null;

      if (lesson.file) {
        const fd = new FormData();
        fd.append("file", lesson.file);
        const uploadRes = await fetch(`${API_BASE}/lessons/${lessonEntity.id}/video`, {
          method: "POST",
          headers: {
            ...(token ? { Authorization: `Bearer ${token}` } : {}),
          },
          body: fd,
        });

        if (!uploadRes.ok) throw new Error("Failed to upload video");
        uploadResult = await uploadRes.json().catch(() => null);
      }

      if (lesson.documentFile) {
        documentResult = await trainingAPI.uploadLessonDocument(lessonEntity.id, lesson.documentFile);
      }

      setLessons((current) =>
        current.map((item) =>
          item.tempId === lesson.tempId
            ? {
                ...item,
                id: lessonEntity.id,
                status: "existing",
                uploadProgress: 100,
                videoUrl: uploadResult?.filename || item.videoUrl || lesson.file?.name,
                documentUrl: documentResult?.filename || item.documentUrl || lesson.documentFile?.name,
                file: undefined,
                documentFile: undefined,
              }
            : item,
        ),
      );

      toast.success(`${lesson.title} uploaded successfully!`);
    } catch (err: any) {
      console.error(err);
      toast.error(`Failed to upload ${lesson.title}`);
      setLessons((current) =>
        current.map((item) =>
          item.tempId === lesson.tempId ? { ...item, status: "error" } : item,
        ),
      );
    }
  };

  const handlePublishCourse = async () => {
    if (!courseId) {
      toast.error("Please save the course first");
      return;
    }

    const uploadedLessons = lessons.filter((lesson) => lesson.status === "existing");
    if (uploadedLessons.length === 0) {
      toast.error("Please upload at least one lesson before publishing");
      return;
    }

    setIsSubmitting(true);
    try {
      await trainingAPI.updateTraining(courseId, {
        status: "PUBLISHED",
        lessons: uploadedLessons.length,
      });
      toast.success("Course published successfully!");
      await loadCourseContent(courseId);

      if (user?.role === "admin") {
        navigate("/admin/trainings");
      } else {
        navigate("/veterinarian/trainings");
      }
    } catch (err: any) {
      console.error("Publish error:", err);
      toast.error(err?.message || "Failed to publish course");
    } finally {
      setIsSubmitting(false);
    }
  };

  const renderManageMode = () => (
    <div className="space-y-6">
      <div className="bg-white p-6 rounded-lg border space-y-4">
        <div className="flex flex-col gap-2 md:flex-row md:items-start md:justify-between">
          <div>
            <p className="text-sm uppercase tracking-wide text-muted-foreground">
              Course Management
            </p>
            <h1 className="text-3xl font-bold text-foreground">
              {courseSummary?.title || courseData.title || "Training Course"}
            </h1>
            <p className="text-muted-foreground mt-1">
              Add lessons, update the course, and attach quizzes to each lesson.
            </p>
          </div>
          <div className="flex gap-2">
            <button
              onClick={() => navigate(user?.role === "admin" ? "/admin/trainings" : "/veterinarian/trainings")}
              className="px-4 py-2 rounded-lg border border-gray-200 text-foreground hover:bg-gray-50"
            >
              Back
            </button>
            <button
              onClick={handlePublishCourse}
              disabled={isSubmitting}
              className="bg-green-600 text-white px-5 py-2 rounded-lg font-medium hover:bg-green-700 transition-all disabled:opacity-60"
            >
              {isSubmitting ? "Saving..." : "Publish / Update"}
            </button>
          </div>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-4 gap-3">
          <div className="rounded-lg border p-4">
            <p className="text-xs text-muted-foreground">Instructor</p>
            <p className="font-medium text-foreground mt-1">
              {courseSummary?.instructorName || courseData.instructor || "Unknown"}
            </p>
          </div>
          <div className="rounded-lg border p-4">
            <p className="text-xs text-muted-foreground">Category</p>
            <p className="font-medium text-foreground mt-1">
              {courseSummary?.category || courseData.category}
            </p>
          </div>
          <div className="rounded-lg border p-4">
            <p className="text-xs text-muted-foreground">Lessons</p>
            <p className="font-medium text-foreground mt-1">
              {lessons.length || courseSummary?.lessons || 0}
            </p>
          </div>
          <div className="rounded-lg border p-4">
            <p className="text-xs text-muted-foreground">Status</p>
            <p className="font-medium text-foreground mt-1">
              {courseSummary?.status || "DRAFT"}
            </p>
          </div>
        </div>
      </div>

      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-2xl font-bold text-foreground">Lessons</h2>
          <p className="text-muted-foreground">
            Existing lessons are listed first. Add new lessons below, then open a quiz for any lesson.
          </p>
        </div>
        <button
          onClick={addLessonDraft}
          className="flex items-center gap-2 px-4 py-2 bg-primary text-white rounded-lg hover:bg-primary/90 transition-all font-medium"
        >
          <Plus className="h-5 w-5" />
          Add Lesson
        </button>
      </div>

      <div className="space-y-4">
        {lessons.length === 0 ? (
          <div className="bg-white border rounded-lg p-10 text-center text-muted-foreground">
            No lessons yet. Add the first lesson to get started.
          </div>
        ) : (
          lessons.map((lesson, idx) => (
            <div
              key={lesson.tempId}
              className="bg-white border rounded-lg p-4 flex items-start gap-4 shadow-sm"
            >
              <div className="bg-gray-100 p-3 rounded h-full flex items-center justify-center">
                <span className="font-bold text-gray-500">#{lesson.sequenceOrder || idx + 1}</span>
              </div>

              <div className="flex-1 space-y-3">
                <div className="space-y-1">
                  <h3 className="w-full font-semibold text-lg text-foreground">
                    {lesson.title}
                  </h3>
                  {lesson.description && (
                    <p className="text-sm text-muted-foreground whitespace-pre-line">
                      {lesson.description}
                    </p>
                  )}
                  <div className="flex flex-wrap gap-2 text-xs">
                    {lesson.duration && (
                      <span className="px-2 py-1 rounded-full bg-gray-100 text-gray-700">
                        {lesson.duration}
                      </span>
                    )}
                    {lesson.externalLink && (
                      <span className="px-2 py-1 rounded-full bg-emerald-50 text-emerald-700">
                        Link attached
                      </span>
                    )}
                    {lesson.documentUrl && (
                      <span className="px-2 py-1 rounded-full bg-blue-50 text-blue-700">
                        Document attached
                      </span>
                    )}
                  </div>
                </div>

                <div className="flex items-center gap-4 flex-wrap">
                  {lesson.status === "existing" ? (
                    <span className="text-green-600 flex items-center gap-2 text-sm font-medium bg-green-50 px-3 py-1 rounded-full">
                      <CheckCircle className="h-4 w-4" />
                      Saved
                    </span>
                  ) : lesson.status === "uploading" ? (
                    <span className="text-blue-600 flex items-center gap-2 text-sm font-medium bg-blue-50 px-3 py-1 rounded-full">
                      <Clock className="h-4 w-4 animate-spin" />
                      Uploading
                    </span>
                  ) : (
                    <>
                      <label className="cursor-pointer flex items-center gap-2 text-sm text-primary hover:bg-blue-50 px-3 py-2 rounded transition-colors">
                        <Film className="h-4 w-4" />
                        {lesson.file ? lesson.file.name : "Select Video File"}
                        <input
                          type="file"
                          className="hidden"
                          accept="video/*"
                          onChange={(e) =>
                            handleLessonFileSelect(lesson.tempId, e.target.files?.[0])
                          }
                        />
                      </label>
                      {lesson.file && (
                        <span className="text-xs text-muted-foreground">
                          {(lesson.file.size / (1024 * 1024)).toFixed(1)} MB
                        </span>
                      )}
                    </>
                  )}
                </div>

                <div className="text-xs text-muted-foreground space-y-1 break-all">
                  {lesson.videoUrl && <p>Video: {lesson.videoUrl}</p>}
                  {lesson.documentUrl && <p>Document: {lesson.documentUrl}</p>}
                  {lesson.externalLink && <p>Link: {lesson.externalLink}</p>}
                  <div className="flex flex-wrap gap-2 pt-2">
                    {lesson.videoUrl && (
                      <button
                        type="button"
                        onClick={() => openLessonResource(lesson.videoUrl, "videos")}
                        className="inline-flex items-center gap-2 rounded-full border border-sky-200 bg-sky-50 px-3 py-1 text-xs font-medium text-sky-700 hover:bg-sky-100"
                      >
                        <Play className="h-3.5 w-3.5" />
                        Open Video
                      </button>
                    )}
                    {lesson.documentUrl && (
                      <button
                        type="button"
                        onClick={() => openLessonResource(lesson.documentUrl, "documents")}
                        className="inline-flex items-center gap-2 rounded-full border border-emerald-200 bg-emerald-50 px-3 py-1 text-xs font-medium text-emerald-700 hover:bg-emerald-100"
                      >
                        <FileText className="h-3.5 w-3.5" />
                        Open Document
                      </button>
                    )}
                    {lesson.externalLink && (
                      <button
                        type="button"
                        onClick={() => window.open(lesson.externalLink, "_blank", "noopener,noreferrer")}
                        className="inline-flex items-center gap-2 rounded-full border border-purple-200 bg-purple-50 px-3 py-1 text-xs font-medium text-purple-700 hover:bg-purple-100"
                      >
                        <LinkIcon className="h-3.5 w-3.5" />
                        Open Link
                      </button>
                    )}
                    <button
                      type="button"
                      onClick={(e) => {
                        e.stopPropagation();
                        if (lesson.id) {
                          openQuizBuilder(lesson.id);
                        }
                      }}
                      title={lesson.quizId ? "View or edit quiz" : "Create a quiz for this lesson"}
                      className={`inline-flex items-center gap-2 rounded-full px-3 py-1 text-xs font-medium hover:bg-amber-100 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-amber-400 focus-visible:ring-offset-2 ${
                        lesson.quizId
                          ? "border border-amber-200 bg-amber-50 text-amber-700"
                          : "border border-gray-200 bg-gray-50 text-gray-500"
                      }`}
                    >
                      <BookOpen className="h-3.5 w-3.5" />
                      {lesson.quizId ? "Quiz attached" : "No quiz yet"}
                    </button>
                  </div>
                </div>
              </div>

              <div className="flex flex-col gap-2">
                {lesson.status === "pending" || lesson.status === "error" ? (
                  <>
                    <button
                      onClick={() => uploadLesson(lesson, idx)}
                      className="bg-primary text-white text-sm px-4 py-2 rounded hover:bg-primary/90 flex items-center gap-2"
                      disabled={!lesson.file && !lesson.documentFile && !lesson.externalLink}
                    >
                      <Upload className="h-3 w-3" />
                      Upload
                    </button>
                    <button
                      onClick={() => removeLesson(lesson)}
                      className="text-red-500 p-2 hover:bg-red-50 rounded"
                      title="Remove draft"
                    >
                      <Trash2 className="h-4 w-4" />
                    </button>
                  </>
                ) : (
                  <>
                    <button
                      onClick={() => openLessonEditor(lesson)}
                      className="text-blue-600 border border-blue-200 bg-blue-50 px-3 py-1 rounded text-sm hover:bg-blue-100 inline-flex items-center gap-2"
                    >
                      <Eye className="h-4 w-4" />
                      Edit Lesson
                    </button>
                    <button
                      onClick={() => openQuizBuilder(lesson.id!)}
                      className="text-green-600 border border-green-200 bg-green-50 px-3 py-1 rounded text-sm hover:bg-green-100 inline-flex items-center gap-2"
                    >
                      <BookOpen className="h-4 w-4" />
                      {lesson.quizId ? "Edit Quiz" : "Add Quiz"}
                    </button>
                    <button
                      onClick={() => removeLesson(lesson)}
                      className="text-red-600 border border-red-200 bg-red-50 px-3 py-1 rounded text-sm hover:bg-red-100 inline-flex items-center gap-2"
                    >
                      <Trash2 className="h-4 w-4" />
                      Delete
                    </button>
                  </>
                )}
              </div>
            </div>
          ))
        )}
      </div>
    </div>
  );

  const renderCreateMode = () => (
    <div className="space-y-6">
      <div className="mb-8">
        <h1 className="text-3xl font-bold text-foreground mb-2">
          {step === 1 ? "Create New Course" : `Add Lessons: ${courseData.title}`}
        </h1>
        <p className="text-muted-foreground">
          {step === 1
            ? "Start by defining the basic details of your training course."
            : "Upload lessons with video, documents, or links. CAHWs will review them before completing the course."}
        </p>
      </div>

      {step === 1 && (
        <form onSubmit={handleCreateOrUpdateCourse} className="space-y-6 bg-white p-6 rounded-lg border">
          <div className="grid grid-cols-2 gap-6">
            <div className="col-span-2">
              <label className="block text-sm font-medium mb-1">Course Title</label>
              <input
                className="w-full border rounded-lg p-2"
                value={courseData.title}
                onChange={(e) => setCourseData({ ...courseData, title: e.target.value })}
                placeholder="e.g. Advanced Cattle Care"
                required
              />
            </div>
            <div className="col-span-2">
              <label className="block text-sm font-medium mb-1">Description</label>
              <textarea
                className="w-full border rounded-lg p-2"
                rows={4}
                value={courseData.description}
                onChange={(e) => setCourseData({ ...courseData, description: e.target.value })}
                placeholder="What will CAHWs learn?"
                required
              />
            </div>
            <div>
              <label className="block text-sm font-medium mb-1">Category</label>
              <select
                className="w-full border rounded-lg p-2"
                value={courseData.category}
                onChange={(e) => setCourseData({ ...courseData, category: e.target.value })}
              >
                {categories.map((category) => (
                  <option key={category} value={category}>
                    {category}
                  </option>
                ))}
              </select>
            </div>
            <div>
              <label className="block text-sm font-medium mb-1">Instructor Name</label>
              <input
                className="w-full border rounded-lg p-2"
                value={courseData.instructor}
                onChange={(e) => setCourseData({ ...courseData, instructor: e.target.value })}
                required
              />
            </div>
          </div>

          <div className="flex justify-end pt-4">
            <button
              type="submit"
              disabled={isSubmitting}
              className="bg-primary text-white px-6 py-2 rounded-lg flex items-center gap-2 hover:opacity-90"
            >
              {isSubmitting ? (
                <Clock className="animate-spin h-4 w-4" />
              ) : (
                <ArrowRight className="h-4 w-4" />
              )}
              Next: Add Lessons
            </button>
          </div>
        </form>
      )}

      {step === 2 && (
        <div className="space-y-6">
          <div className="space-y-4">
            {lessons.map((lesson, idx) => (
              <div
                key={lesson.tempId}
                className="bg-white border rounded-lg p-4 flex items-start gap-4 shadow-sm"
              >
                <div className="bg-gray-100 p-3 rounded h-full flex items-center justify-center">
                  <span className="font-bold text-gray-500">#{lesson.sequenceOrder || idx + 1}</span>
                </div>

                <div className="flex-1 space-y-3">
                  <input
                    className="w-full font-semibold text-lg border-b border-transparent focus:border-primary focus:outline-none p-1"
                    value={lesson.title}
                    onChange={(e) => updateLessonTitle(lesson.tempId, e.target.value)}
                    placeholder="Lesson Title"
                    disabled={lesson.status === "completed" || lesson.status === "uploading"}
                  />

                  <textarea
                    className="w-full border rounded-lg p-2 text-sm"
                    rows={2}
                    value={lesson.description || ""}
                    onChange={(e) => updateLessonDescription(lesson.tempId, e.target.value)}
                    placeholder="Lesson description"
                    disabled={lesson.status === "completed" || lesson.status === "uploading"}
                  />

                  <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                    <input
                      className="w-full border rounded-lg p-2 text-sm"
                      value={lesson.duration || ""}
                      onChange={(e) => updateLessonDuration(lesson.tempId, e.target.value)}
                      placeholder="Duration e.g. 15 min"
                      disabled={lesson.status === "completed" || lesson.status === "uploading"}
                    />
                    <input
                      className="w-full border rounded-lg p-2 text-sm"
                      value={lesson.externalLink || ""}
                      onChange={(e) => updateLessonLink(lesson.tempId, e.target.value)}
                      placeholder="Supporting link (optional)"
                      disabled={lesson.status === "completed" || lesson.status === "uploading"}
                    />
                  </div>

                <div className="flex items-center gap-4 flex-wrap">
                  {lesson.status === "completed" ? (
                    <span className="text-green-600 flex items-center gap-2 text-sm font-medium bg-green-50 px-3 py-1 rounded-full">
                      <CheckCircle className="h-4 w-4" />
                      Uploaded
                      </span>
                    ) : (
                      <>
                        <label className="cursor-pointer flex items-center gap-2 text-sm text-primary hover:bg-blue-50 px-3 py-2 rounded transition-colors">
                          <Film className="h-4 w-4" />
                          {lesson.file ? lesson.file.name : "Select Video File"}
                          <input
                            type="file"
                            className="hidden"
                            accept="video/*"
                            onChange={(e) =>
                              handleLessonFileSelect(lesson.tempId, e.target.files?.[0])
                            }
                            disabled={lesson.status === "uploading"}
                          />
                      </label>
                      {lesson.file && (
                        <span className="text-xs text-muted-foreground">
                          {(lesson.file.size / (1024 * 1024)).toFixed(1)} MB
                        </span>
                      )}
                        <label className="cursor-pointer flex items-center gap-2 text-sm text-blue-600 hover:bg-blue-50 px-3 py-2 rounded transition-colors">
                          <FileText className="h-4 w-4" />
                          {lesson.documentFile ? lesson.documentFile.name : "Select Document"}
                          <input
                            type="file"
                            className="hidden"
                            accept=".pdf,.doc,.docx,.ppt,.pptx,image/*"
                            onChange={(e) =>
                              handleLessonDocumentSelect(lesson.tempId, e.target.files?.[0])
                            }
                            disabled={lesson.status === "uploading"}
                          />
                        </label>
                        {lesson.documentFile && (
                          <span className="text-xs text-muted-foreground">
                            {(lesson.documentFile.size / (1024 * 1024)).toFixed(1)} MB
                          </span>
                        )}
                      </>
                    )}
                  </div>

                  {lesson.status === "completed" && (
                    <div className="flex flex-wrap gap-2 pt-1">
                      {lesson.videoUrl && (
                        <button
                          type="button"
                          onClick={() => openLessonResource(lesson.videoUrl, "videos")}
                          className="inline-flex items-center gap-2 rounded-full border border-sky-200 bg-sky-50 px-3 py-1 text-xs font-medium text-sky-700 hover:bg-sky-100"
                        >
                          <Play className="h-3.5 w-3.5" />
                          Open Video
                        </button>
                      )}
                      {lesson.documentUrl && (
                        <button
                          type="button"
                          onClick={() => openLessonResource(lesson.documentUrl, "documents")}
                          className="inline-flex items-center gap-2 rounded-full border border-emerald-200 bg-emerald-50 px-3 py-1 text-xs font-medium text-emerald-700 hover:bg-emerald-100"
                        >
                          <FileText className="h-3.5 w-3.5" />
                          Open Document
                        </button>
                      )}
                      {lesson.externalLink && (
                        <button
                          type="button"
                          onClick={() => window.open(lesson.externalLink, "_blank", "noopener,noreferrer")}
                          className="inline-flex items-center gap-2 rounded-full border border-purple-200 bg-purple-50 px-3 py-1 text-xs font-medium text-purple-700 hover:bg-purple-100"
                        >
                          <LinkIcon className="h-3.5 w-3.5" />
                          Open Link
                        </button>
                      )}
                      <button
                        type="button"
                        onClick={(e) => {
                          e.stopPropagation();
                          if (lesson.id) {
                            openQuizBuilder(lesson.id);
                          }
                        }}
                        title={lesson.quizId ? "View or edit quiz" : "Create a quiz for this lesson"}
                        className={`inline-flex items-center gap-2 rounded-full px-3 py-1 text-xs font-medium hover:bg-amber-100 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-amber-400 focus-visible:ring-offset-2 ${
                          lesson.quizId
                            ? "border border-amber-200 bg-amber-50 text-amber-700"
                            : "border border-gray-200 bg-gray-50 text-gray-500"
                        }`}
                      >
                        <BookOpen className="h-3.5 w-3.5" />
                        {lesson.quizId ? "Quiz attached" : "No quiz yet"}
                      </button>
                    </div>
                  )}
                </div>

                <div className="flex flex-col gap-2">
                  {lesson.status === "pending" || lesson.status === "error" ? (
                    <>
                      <button
                        onClick={() => uploadLesson(lesson, idx)}
                        className="bg-primary text-white text-sm px-4 py-2 rounded hover:bg-primary/90 flex items-center gap-2"
                        disabled={!lesson.file && !lesson.documentFile && !lesson.externalLink}
                      >
                        <Upload className="h-3 w-3" />
                        Upload
                      </button>
                      <button
                        onClick={() => removeLesson(lesson)}
                        className="text-red-500 p-2 hover:bg-red-50 rounded"
                      >
                        <Trash2 className="h-4 w-4" />
                      </button>
                    </>
                  ) : lesson.status === "completed" ? (
                    <button
                      onClick={() => openQuizBuilder(lesson.id!)}
                      className="text-green-600 border border-green-200 bg-green-50 px-3 py-1 rounded text-sm hover:bg-green-100 inline-flex items-center gap-2"
                      title={lesson.quizId ? "View or edit quiz" : "Create a quiz for this lesson"}
                    >
                      <BookOpen className="h-4 w-4" />
                      {lesson.quizId ? "View/Edit Quiz" : "Add Quiz"}
                    </button>
                  ) : (
                    <Clock className="animate-spin text-primary h-5 w-5" />
                  )}
                </div>
              </div>
            ))}

            <button
              onClick={addLessonDraft}
              className="w-full py-4 border-2 border-dashed border-gray-300 rounded-lg text-gray-500 hover:border-primary hover:text-primary hover:bg-blue-50 transition-all flex items-center justify-center gap-2"
            >
              <Plus className="h-5 w-5" />
              Add Another Lesson
            </button>
          </div>

          <div className="flex justify-between pt-6 border-t">
            <button
              onClick={() => {
                if (user?.role === "admin") {
                  navigate("/admin/trainings");
                } else {
                  navigate("/veterinarian/trainings");
                }
              }}
              className="text-muted-foreground hover:text-foreground"
            >
              Save Draft & Exit
            </button>
            <button
              onClick={handlePublishCourse}
              className="bg-green-600 text-white px-8 py-3 rounded-lg font-bold shadow-lg hover:bg-green-700 transition-all flex items-center gap-2"
            >
              <CheckCircle className="h-5 w-5" />
              Publish Course
            </button>
          </div>
        </div>
      )}
    </div>
  );

  if (isLoadingTraining) {
    return (
      <SidebarLayout>
        <div className="max-w-5xl mx-auto p-6">
          <div className="bg-white border rounded-lg p-12 text-center text-muted-foreground">
            Loading course content...
          </div>
        </div>
      </SidebarLayout>
    );
  }

  return (
    <SidebarLayout>
      <div className="max-w-5xl mx-auto p-6">
        {isManageMode ? renderManageMode() : renderCreateMode()}
      </div>

      {editingLessonId && editingLessonDraft && (
        <div className="fixed inset-0 z-50 bg-black/60 flex items-center justify-center p-4">
          <div className="bg-white rounded-xl w-full max-w-3xl max-h-[90vh] overflow-y-auto p-6 space-y-5">
            <div className="flex items-start justify-between">
              <div>
                <p className="text-xs uppercase tracking-wide text-muted-foreground">
                  Edit Lesson
                </p>
                <h2 className="text-2xl font-bold text-foreground">
                  {editingLessonDraft.title || "Lesson"}
                </h2>
              </div>
              <button onClick={closeLessonEditor} className="p-2 hover:bg-gray-100 rounded-full">
                <Trash2 className="h-5 w-5 text-gray-400 rotate-45" />
              </button>
            </div>

            <div className="space-y-4">
              <div>
                <label className="block text-sm font-medium mb-1">Title</label>
                <input
                  className="w-full border rounded-lg p-2"
                  value={editingLessonDraft.title || ""}
                  onChange={(e) =>
                    setEditingLessonDraft({ ...editingLessonDraft, title: e.target.value })
                  }
                />
              </div>
              <div>
                <label className="block text-sm font-medium mb-1">Description</label>
                <textarea
                  className="w-full border rounded-lg p-2"
                  rows={3}
                  value={editingLessonDraft.description || ""}
                  onChange={(e) =>
                    setEditingLessonDraft({ ...editingLessonDraft, description: e.target.value })
                  }
                />
              </div>
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                <div>
                  <label className="block text-sm font-medium mb-1">Duration</label>
                  <input
                    className="w-full border rounded-lg p-2"
                    value={editingLessonDraft.duration || ""}
                    onChange={(e) =>
                      setEditingLessonDraft({ ...editingLessonDraft, duration: e.target.value })
                    }
                  />
                </div>
                <div>
                  <label className="block text-sm font-medium mb-1">Sequence Order</label>
                  <input
                    type="number"
                    className="w-full border rounded-lg p-2"
                    value={editingLessonDraft.sequenceOrder || 1}
                    onChange={(e) =>
                      setEditingLessonDraft({
                        ...editingLessonDraft,
                        sequenceOrder: Number(e.target.value),
                      })
                    }
                  />
                </div>
              </div>
              <div>
                <label className="block text-sm font-medium mb-1">External Link</label>
                <input
                  className="w-full border rounded-lg p-2"
                  value={editingLessonDraft.externalLink || ""}
                  onChange={(e) =>
                    setEditingLessonDraft({ ...editingLessonDraft, externalLink: e.target.value })
                  }
                  placeholder="https://..."
                />
              </div>
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                <label className="cursor-pointer flex items-center gap-2 text-sm text-primary hover:bg-blue-50 px-3 py-2 rounded border">
                  <Film className="h-4 w-4" />
                  {editingLessonVideoFile ? editingLessonVideoFile.name : "Replace Video"}
                  <input
                    type="file"
                    className="hidden"
                    accept="video/*"
                    onChange={(e) => setEditingLessonVideoFile(e.target.files?.[0] || null)}
                  />
                </label>
                <label className="cursor-pointer flex items-center gap-2 text-sm text-blue-600 hover:bg-blue-50 px-3 py-2 rounded border">
                  <FileText className="h-4 w-4" />
                  {editingLessonDocumentFile ? editingLessonDocumentFile.name : "Replace Document"}
                  <input
                    type="file"
                    className="hidden"
                    accept=".pdf,.doc,.docx,.ppt,.pptx,image/*"
                    onChange={(e) => setEditingLessonDocumentFile(e.target.files?.[0] || null)}
                  />
                </label>
              </div>
            </div>

            <div className="flex justify-end gap-3 pt-4 border-t">
              <button
                onClick={closeLessonEditor}
                className="px-5 py-2 rounded-lg border border-gray-200 text-foreground hover:bg-gray-50"
              >
                Cancel
              </button>
              <button
                onClick={saveLessonChanges}
                disabled={savingLessonChanges}
                className="px-5 py-2 rounded-lg bg-primary text-white font-medium hover:bg-primary/90 disabled:opacity-60"
              >
                {savingLessonChanges ? "Saving..." : "Save Lesson"}
              </button>
            </div>
          </div>
        </div>
      )}

      {showQuizModal && activeLessonId && (
        <QuizBuilder lessonId={activeLessonId} onClose={() => void closeQuizBuilder()} />
      )}

      <CustomAlert
        open={!!lessonToDelete}
        onOpenChange={(open) => {
          if (!open && !isDeletingLesson) {
            setLessonToDelete(null);
          }
        }}
        title="Delete Lesson"
        description="This will permanently remove the lesson, its quiz, and its progress records."
        icon={Trash2}
        iconColor="text-red-600"
        actionLabel={isDeletingLesson ? "Deleting..." : "Delete Lesson"}
        actionColor="bg-red-600 hover:bg-red-700"
        onAction={confirmDeleteLesson}
        cancelLabel="Cancel"
        showCancel={true}
      />
    </SidebarLayout>
  );
}
