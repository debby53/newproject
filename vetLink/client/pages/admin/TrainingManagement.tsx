import { useEffect, useState, type FormEvent } from "react";
import SidebarLayout from "@/components/SidebarLayout";
import { trainingAPI, userAPI } from "@/lib/apiService";
import {
  Plus,
  Edit,
  Trash2,
  Eye,
  Upload,
  CheckCircle,
  BookOpen,
} from "lucide-react";
import { toast } from "sonner";
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Textarea } from "@/components/ui/textarea";
import { useNavigate } from "react-router-dom";

interface TrainingRecord {
  id: number;
  title: string;
  description: string;
  category?: string;
  duration?: string;
  lessons: number;
  instructorId?: number | null;
  instructorName?: string | null;
  status: string;
  materials?: string | null;
  videoUrl?: string | null;
  enrolledCount: number;
  completedCount: number;
}

const formatStatusLabel = (status?: string) => {
  if (!status) return "Unknown";
  return status
    .toLowerCase()
    .replace(/_/g, " ")
    .replace(/\b\w/g, (match) => match.toUpperCase());
};

const getStatusClasses = (status?: string) => {
  switch (status) {
    case "PUBLISHED":
      return "bg-green-100 text-green-700";
    case "ARCHIVED":
      return "bg-gray-100 text-gray-700";
    case "DRAFT":
      return "bg-amber-100 text-amber-700";
    default:
      return "bg-blue-100 text-blue-700";
  }
};

export default function AdminTrainingManagement() {
  const navigate = useNavigate();
  const [trainings, setTrainings] = useState<TrainingRecord[]>([]);
  const [isLoading, setIsLoading] = useState(false);
  const [filterStatus, setFilterStatus] = useState<"all" | "PUBLISHED" | "DRAFT" | "ARCHIVED">("all");
  const [selectedTraining, setSelectedTraining] = useState<TrainingRecord | null>(null);
  const [editingTraining, setEditingTraining] = useState<TrainingRecord | null>(null);
  const [trainingToDelete, setTrainingToDelete] = useState<TrainingRecord | null>(null);
  const [isSaving, setIsSaving] = useState(false);
  const [isDeleting, setIsDeleting] = useState(false);
  const [isDetailsOpen, setIsDetailsOpen] = useState(false);
  const [isEditOpen, setIsEditOpen] = useState(false);

  useEffect(() => {
    loadTrainings();
  }, []);

  const loadTrainings = async () => {
    setIsLoading(true);
    try {
      const trainingData = await trainingAPI.getAllTrainings();

      const trainingsWithCounts = await Promise.all(
        trainingData.map(async (training: any) => {
          let enrollments: any[] = [];
          let lessonCount = Number(training.lessons ?? 0);
          let instructorName = training.instructorName ?? "";
          try {
            enrollments = await trainingAPI.getTrainingEnrollments(training.id);
          } catch (enrollmentErr) {
            console.error(`Failed to load enrollments for training ${training.id}:`, enrollmentErr);
          }

          try {
            const lessons = await trainingAPI.getCourseLessons(training.id);
            lessonCount = lessons.length || lessonCount;
          } catch (lessonErr) {
            console.error(`Failed to load lessons for training ${training.id}:`, lessonErr);
          }

          if (!instructorName && training.instructorId) {
            try {
              const instructor = await userAPI.getUserById(Number(training.instructorId));
              instructorName = instructor?.name || "Unknown instructor";
            } catch (instructorErr) {
              console.error(`Failed to load instructor for training ${training.id}:`, instructorErr);
              instructorName = "Unknown instructor";
            }
          }

          return {
            id: training.id,
            title: training.title ?? "",
            description: training.description ?? "",
            category: training.category ?? "",
            duration: training.duration ?? "",
            lessons: lessonCount,
            instructorId: training.instructorId ?? null,
            instructorName,
            status: training.status ?? "DRAFT",
            materials: training.materials ?? "",
            videoUrl: training.videoUrl ?? "",
            enrolledCount: enrollments.length,
            completedCount: enrollments.filter((enrollment: any) => enrollment.status === "COMPLETED").length,
          };
        }),
      );

      setTrainings(trainingsWithCounts);
    } catch (err) {
      console.error("Failed to load trainings:", err);
      toast.error("Failed to load trainings");
    } finally {
      setIsLoading(false);
    }
  };

  const openDetails = (training: TrainingRecord) => {
    setSelectedTraining(training);
    setIsDetailsOpen(true);
  };

  const openEdit = (training: TrainingRecord) => {
    setEditingTraining({ ...training });
    setIsEditOpen(true);
  };

  const handleSaveTraining = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (!editingTraining) return;

    setIsSaving(true);
    try {
      await trainingAPI.updateTraining(editingTraining.id, {
        title: editingTraining.title,
        description: editingTraining.description,
        category: editingTraining.category,
        duration: editingTraining.duration,
        lessons: Number(editingTraining.lessons) || 0,
        status: editingTraining.status,
        materials: editingTraining.materials,
        videoUrl: editingTraining.videoUrl,
      });

      toast.success("Training updated successfully");
      setIsEditOpen(false);
      setEditingTraining(null);
      await loadTrainings();
    } catch (err: any) {
      console.error("Failed to update training:", err);
      toast.error(err?.message || "Failed to update training");
    } finally {
      setIsSaving(false);
    }
  };

  const handleToggleStatus = async (training: TrainingRecord) => {
    const nextStatus = training.status === "ARCHIVED" ? "PUBLISHED" : "ARCHIVED";

    try {
      await trainingAPI.updateTraining(training.id, { status: nextStatus });
      toast.success(`Training ${nextStatus.toLowerCase()} successfully`);
      await loadTrainings();
    } catch (err: any) {
      console.error("Failed to update training status:", err);
      toast.error(err?.message || "Failed to update training status");
    }
  };

  const handleDeleteTraining = async () => {
    if (!trainingToDelete) return;

    setIsDeleting(true);
    try {
      await trainingAPI.deleteTraining(trainingToDelete.id);
      toast.success("Training deleted successfully");
      setTrainingToDelete(null);
      await loadTrainings();
    } catch (err: any) {
      console.error("Failed to delete training:", err);
      toast.error(err?.message || "Failed to delete training");
    } finally {
      setIsDeleting(false);
    }
  };

  const visibleTrainings = trainings.filter((training) => {
    if (filterStatus === "all") return true;
    return training.status === filterStatus;
  });

  const totalEnrollments = trainings.reduce((sum, training) => sum + training.enrolledCount, 0);
  const publishedCount = trainings.filter((training) => training.status === "PUBLISHED").length;
  const archivedCount = trainings.filter((training) => training.status === "ARCHIVED").length;

  return (
    <SidebarLayout>
      <div className="max-w-7xl mx-auto p-6 space-y-6">
        <div className="flex flex-col gap-4 md:flex-row md:items-start md:justify-between">
          <div>
            <h1 className="text-4xl font-bold text-foreground">Training Management</h1>
            <p className="text-muted-foreground mt-1">
              Manage all training courses available to CAHWs
            </p>
          </div>
          <button
            onClick={() => navigate("/admin/training/new")}
            className="flex items-center gap-2 px-4 py-2 bg-primary text-white rounded-lg hover:bg-primary/90 transition-all font-medium"
          >
            <Plus className="h-5 w-5" />
            Add Training
          </button>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
          <div className="bg-white rounded-lg border border-gray-200 p-4">
            <p className="text-sm text-muted-foreground mb-1">Total Trainings</p>
            <p className="text-3xl font-bold text-foreground">{trainings.length}</p>
          </div>
          <div className="bg-white rounded-lg border border-gray-200 p-4">
            <p className="text-sm text-muted-foreground mb-1">Published Courses</p>
            <p className="text-3xl font-bold text-green-600">{publishedCount}</p>
          </div>
          <div className="bg-white rounded-lg border border-gray-200 p-4">
            <p className="text-sm text-muted-foreground mb-1">Archived Courses</p>
            <p className="text-3xl font-bold text-gray-600">{archivedCount}</p>
          </div>
          <div className="bg-white rounded-lg border border-gray-200 p-4">
            <p className="text-sm text-muted-foreground mb-1">Total Enrollments</p>
            <p className="text-3xl font-bold text-blue-600">{totalEnrollments}</p>
          </div>
        </div>

        <div className="flex flex-wrap gap-2">
          {(["all", "PUBLISHED", "DRAFT", "ARCHIVED"] as const).map((status) => (
            <button
              key={status}
              onClick={() => setFilterStatus(status)}
              className={`px-3 py-2 rounded-lg text-sm font-medium border transition-all ${
                filterStatus === status
                  ? "bg-primary text-white border-primary"
                  : "bg-white text-foreground border-gray-200 hover:bg-gray-50"
              }`}
            >
              {status === "all" ? "All" : formatStatusLabel(status)}
            </button>
          ))}
        </div>

        <div className="bg-white rounded-lg border border-gray-200 overflow-hidden">
          {isLoading ? (
            <div className="p-12 text-center text-muted-foreground">Loading trainings...</div>
          ) : visibleTrainings.length === 0 ? (
            <div className="p-12 text-center">
              <Upload className="h-12 w-12 text-gray-400 mx-auto mb-4" />
              <h3 className="text-lg font-semibold text-foreground mb-2">No trainings found</h3>
              <p className="text-muted-foreground mb-4">
                Try a different filter or add a new course.
              </p>
              <button
                onClick={() => navigate("/admin/training/new")}
                className="px-4 py-2 bg-primary text-white rounded-lg hover:bg-primary/90 transition-all inline-flex items-center gap-2"
              >
                <Plus className="h-4 w-4" />
                Upload Training
              </button>
            </div>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full">
                <thead className="bg-gray-50 border-b border-gray-200">
                  <tr>
                    <th className="px-6 py-3 text-left text-sm font-semibold text-foreground">
                      Course Title
                    </th>
                    <th className="px-6 py-3 text-left text-sm font-semibold text-foreground">
                      Category
                    </th>
                    <th className="px-6 py-3 text-left text-sm font-semibold text-foreground">
                      Instructor
                    </th>
                    <th className="px-6 py-3 text-left text-sm font-semibold text-foreground">
                      Enrollments
                    </th>
                    <th className="px-6 py-3 text-left text-sm font-semibold text-foreground">
                      Status
                    </th>
                    <th className="px-6 py-3 text-left text-sm font-semibold text-foreground">
                      Actions
                    </th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-200">
                  {visibleTrainings.map((training) => (
                    <tr key={training.id} className="hover:bg-gray-50 transition-colors">
                      <td className="px-6 py-4">
                        <div className="space-y-1">
                          <p className="font-medium text-foreground">{training.title}</p>
                          <p className="text-sm text-muted-foreground">
                            {training.duration || "No duration set"}{" "}
                            {training.lessons ? `- ${training.lessons} lessons` : "- No lessons yet"}
                          </p>
                        </div>
                      </td>
                      <td className="px-6 py-4 text-sm text-foreground">
                        {training.category || "Uncategorized"}
                      </td>
                      <td className="px-6 py-4 text-sm text-foreground">
                        <div className="space-y-1">
                          <p className="font-medium">{training.instructorName || "Unknown instructor"}</p>
                          {training.instructorId ? (
                            <p className="text-xs text-muted-foreground">ID: {training.instructorId}</p>
                          ) : null}
                        </div>
                      </td>
                      <td className="px-6 py-4 text-sm text-foreground">
                        <div className="space-y-1">
                          <p className="font-medium">{training.enrolledCount} enrolled</p>
                          <p className="text-xs text-muted-foreground">
                            {training.completedCount} completed
                          </p>
                        </div>
                      </td>
                      <td className="px-6 py-4">
                        <span
                          className={`px-3 py-1 rounded-full text-xs font-semibold ${getStatusClasses(
                            training.status,
                          )}`}
                        >
                          {formatStatusLabel(training.status)}
                        </span>
                      </td>
                      <td className="px-6 py-4">
                        <div className="flex items-center gap-2">
                          <button
                            onClick={() => openDetails(training)}
                            className="p-2 hover:bg-gray-200 rounded transition-all"
                            title="View details"
                          >
                            <Eye className="h-4 w-4 text-gray-600" />
                          </button>
                          <button
                            onClick={() => openEdit(training)}
                            className="p-2 hover:bg-gray-200 rounded transition-all"
                            title="Edit"
                          >
                            <Edit className="h-4 w-4 text-blue-600" />
                          </button>
                          <button
                            onClick={() => navigate(`/admin/training/${training.id}/edit`)}
                            className="p-2 hover:bg-gray-200 rounded transition-all"
                            title="Manage lessons and quizzes"
                          >
                            <BookOpen className="h-4 w-4 text-green-600" />
                          </button>
                          <button
                            onClick={() => handleToggleStatus(training)}
                            className="p-2 hover:bg-gray-200 rounded transition-all"
                            title={training.status === "ARCHIVED" ? "Restore" : "Archive"}
                          >
                            <CheckCircle
                              className={`h-4 w-4 ${
                                training.status === "ARCHIVED" ? "text-gray-500" : "text-green-600"
                              }`}
                            />
                          </button>
                          <button
                            onClick={() => setTrainingToDelete(training)}
                            className="p-2 hover:bg-red-100 rounded transition-all"
                            title="Delete"
                          >
                            <Trash2 className="h-4 w-4 text-red-600" />
                          </button>
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      </div>

      <Dialog
        open={isDetailsOpen}
        onOpenChange={(open) => {
          setIsDetailsOpen(open);
          if (!open) setSelectedTraining(null);
        }}
      >
        <DialogContent className="max-w-3xl max-h-[90vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>{selectedTraining?.title || "Training Details"}</DialogTitle>
            <DialogDescription>
              Real course details pulled from the backend.
            </DialogDescription>
          </DialogHeader>

          {selectedTraining && (
            <div className="space-y-6">
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                <div className="rounded-lg border p-4">
                  <p className="text-sm text-muted-foreground">Instructor</p>
                  <p className="font-semibold text-foreground mt-1">
                    {selectedTraining.instructorName || "Unknown instructor"}
                  </p>
                </div>
                <div className="rounded-lg border p-4">
                  <p className="text-sm text-muted-foreground">Status</p>
                  <span
                    className={`mt-1 inline-flex px-3 py-1 rounded-full text-xs font-semibold ${getStatusClasses(
                      selectedTraining.status,
                    )}`}
                  >
                    {formatStatusLabel(selectedTraining.status)}
                  </span>
                </div>
                <div className="rounded-lg border p-4">
                  <p className="text-sm text-muted-foreground">Duration</p>
                  <p className="font-semibold text-foreground mt-1">
                    {selectedTraining.duration || "Not set"}
                  </p>
                </div>
                <div className="rounded-lg border p-4">
                  <p className="text-sm text-muted-foreground">Lessons</p>
                  <p className="font-semibold text-foreground mt-1">
                    {selectedTraining.lessons}
                  </p>
                </div>
                <div className="rounded-lg border p-4">
                  <p className="text-sm text-muted-foreground">Enrollments</p>
                  <p className="font-semibold text-foreground mt-1">
                    {selectedTraining.enrolledCount}
                  </p>
                </div>
                <div className="rounded-lg border p-4">
                  <p className="text-sm text-muted-foreground">Completed</p>
                  <p className="font-semibold text-foreground mt-1">
                    {selectedTraining.completedCount}
                  </p>
                </div>
              </div>

              <div className="space-y-3">
                <div>
                  <p className="text-sm font-medium text-foreground mb-1">Description</p>
                  <p className="text-sm text-muted-foreground whitespace-pre-line">
                    {selectedTraining.description || "No description provided."}
                  </p>
                </div>
                <div>
                  <p className="text-sm font-medium text-foreground mb-1">Category</p>
                  <p className="text-sm text-muted-foreground">
                    {selectedTraining.category || "Uncategorized"}
                  </p>
                </div>
                <div>
                  <p className="text-sm font-medium text-foreground mb-1">Materials</p>
                  <p className="text-sm text-muted-foreground">
                    {selectedTraining.materials || "No materials attached."}
                  </p>
                </div>
                <div>
                  <p className="text-sm font-medium text-foreground mb-1">Video</p>
                  <p className="text-sm text-muted-foreground">
                    {selectedTraining.videoUrl || "No video attached."}
                  </p>
                </div>
              </div>
            </div>
          )}
        </DialogContent>
      </Dialog>

      <Dialog
        open={isEditOpen}
        onOpenChange={(open) => {
          setIsEditOpen(open);
          if (!open) setEditingTraining(null);
        }}
      >
        <DialogContent className="max-w-3xl max-h-[90vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>Edit Training</DialogTitle>
            <DialogDescription>
              Update the training record and save the changes to the backend.
            </DialogDescription>
          </DialogHeader>

          {editingTraining && (
            <form onSubmit={handleSaveTraining} className="space-y-4">
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                <div className="space-y-2 md:col-span-2">
                  <label className="text-sm font-medium text-foreground">Course Title</label>
                  <Input
                    value={editingTraining.title}
                    onChange={(event) =>
                      setEditingTraining({ ...editingTraining, title: event.target.value })
                    }
                    placeholder="Course title"
                    required
                  />
                </div>
                <div className="space-y-2 md:col-span-2">
                  <label className="text-sm font-medium text-foreground">Description</label>
                  <Textarea
                    value={editingTraining.description}
                    onChange={(event) =>
                      setEditingTraining({ ...editingTraining, description: event.target.value })
                    }
                    placeholder="Training description"
                    rows={4}
                    required
                  />
                </div>
                <div className="space-y-2">
                  <label className="text-sm font-medium text-foreground">Category</label>
                  <Input
                    value={editingTraining.category || ""}
                    onChange={(event) =>
                      setEditingTraining({ ...editingTraining, category: event.target.value })
                    }
                    placeholder="Training category"
                  />
                </div>
                <div className="space-y-2">
                  <label className="text-sm font-medium text-foreground">Duration</label>
                  <Input
                    value={editingTraining.duration || ""}
                    onChange={(event) =>
                      setEditingTraining({ ...editingTraining, duration: event.target.value })
                    }
                    placeholder="e.g. 8 hours"
                  />
                </div>
                <div className="space-y-2">
                  <label className="text-sm font-medium text-foreground">Lessons</label>
                  <Input
                    type="number"
                    min={0}
                    value={editingTraining.lessons}
                    onChange={(event) =>
                      setEditingTraining({
                        ...editingTraining,
                        lessons: Number(event.target.value),
                      })
                    }
                  />
                </div>
                <div className="space-y-2">
                  <label className="text-sm font-medium text-foreground">Status</label>
                  <select
                    className="w-full h-10 rounded-md border border-input bg-background px-3 py-2 text-sm"
                    value={editingTraining.status}
                    onChange={(event) =>
                      setEditingTraining({ ...editingTraining, status: event.target.value })
                    }
                  >
                    <option value="DRAFT">Draft</option>
                    <option value="PUBLISHED">Published</option>
                    <option value="ARCHIVED">Archived</option>
                  </select>
                </div>
                <div className="space-y-2 md:col-span-2">
                  <label className="text-sm font-medium text-foreground">Instructor</label>
                  <Input value={editingTraining.instructorName || ""} disabled />
                </div>
                <div className="space-y-2 md:col-span-2">
                  <label className="text-sm font-medium text-foreground">Materials</label>
                  <Textarea
                    value={editingTraining.materials || ""}
                    onChange={(event) =>
                      setEditingTraining({ ...editingTraining, materials: event.target.value })
                    }
                    placeholder="Materials or supporting resources"
                    rows={3}
                  />
                </div>
                <div className="space-y-2 md:col-span-2">
                  <label className="text-sm font-medium text-foreground">Video URL</label>
                  <Input
                    value={editingTraining.videoUrl || ""}
                    onChange={(event) =>
                      setEditingTraining({ ...editingTraining, videoUrl: event.target.value })
                    }
                    placeholder="Video file name or URL"
                  />
                </div>
              </div>

              <DialogFooter>
                <button
                  type="button"
                  onClick={() => setIsEditOpen(false)}
                  className="px-4 py-2 rounded-lg border border-gray-200 text-foreground hover:bg-gray-50"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  disabled={isSaving}
                  className="px-4 py-2 rounded-lg bg-primary text-white hover:bg-primary/90 disabled:opacity-60"
                >
                  {isSaving ? "Saving..." : "Save Changes"}
                </button>
                <button
                  type="button"
                  onClick={() => {
                    if (editingTraining) {
                      setIsEditOpen(false);
                      navigate(`/admin/training/${editingTraining.id}/edit`);
                    }
                  }}
                  className="px-4 py-2 rounded-lg bg-green-600 text-white hover:bg-green-700"
                >
                  Manage Lessons & Quizzes
                </button>
              </DialogFooter>
            </form>
          )}
        </DialogContent>
      </Dialog>

      {trainingToDelete && (
        <AlertDialog
          open={!!trainingToDelete}
          onOpenChange={(open) => {
            if (!open) setTrainingToDelete(null);
          }}
        >
          <AlertDialogContent>
            <AlertDialogHeader>
              <AlertDialogTitle>Delete training?</AlertDialogTitle>
              <AlertDialogDescription>
                This will permanently delete {trainingToDelete.title}. This action cannot be undone.
              </AlertDialogDescription>
            </AlertDialogHeader>
            <AlertDialogFooter>
              <AlertDialogCancel onClick={() => setTrainingToDelete(null)}>
                Cancel
              </AlertDialogCancel>
              <AlertDialogAction
                onClick={handleDeleteTraining}
                className="bg-red-600 text-white hover:bg-red-700"
                disabled={isDeleting}
              >
                {isDeleting ? "Deleting..." : "Delete"}
              </AlertDialogAction>
            </AlertDialogFooter>
          </AlertDialogContent>
        </AlertDialog>
      )}
    </SidebarLayout>
  );
}
