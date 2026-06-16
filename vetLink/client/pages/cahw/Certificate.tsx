import { useState, useEffect } from "react";
import { useParams, useNavigate } from "react-router-dom";
import SidebarLayout from "@/components/SidebarLayout";
import { Award, Download, Share2, ArrowRight, CheckCircle } from "lucide-react";
import { useAuth } from "@/lib/AuthContext";
import { trainingAPI, userTrainingAPI } from "@/lib/apiService";
import { toast } from "sonner";
import jsPDF from "jspdf";
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";

export default function Certificate() {
  const { enrollmentId } = useParams();
  const navigate = useNavigate();
  const { user } = useAuth();
  const [enrollment, setEnrollment] = useState<any>(null);
  const [training, setTraining] = useState<any>(null);
  const [isLoading, setIsLoading] = useState(false);
  const [showCopiedAlert, setShowCopiedAlert] = useState(false);

  useEffect(() => {
    loadCertificateData();
  }, [enrollmentId]);

  const loadCertificateData = async () => {
    setIsLoading(true);
    try {
      const enrollmentData = await userTrainingAPI.getEnrollmentById(Number(enrollmentId));
      if (enrollmentData?.status !== "COMPLETED") {
        toast.error("This certificate is only available after completing the course.");
        navigate("/cahw/trainings");
        return;
      }
      setEnrollment(enrollmentData);

      const trainingData = await trainingAPI.getTrainingById(Number(enrollmentData.trainingId));
      setTraining(trainingData);
    } catch (err) {
      console.error("Failed to load certificate data:", err);
      toast.error("Failed to load certificate data");
    } finally {
      setIsLoading(false);
    }
  };

  const downloadCertificate = () => {
    if (!user?.name || !training?.title) return;

    const doc = new jsPDF({ orientation: "landscape", unit: "pt", format: "a4" });
    const pageWidth = doc.internal.pageSize.getWidth();
    const pageHeight = doc.internal.pageSize.getHeight();

    doc.setFillColor(37, 99, 235);
    doc.rect(0, 0, pageWidth, pageHeight, "F");
    doc.setDrawColor(234, 179, 8);
    doc.setLineWidth(6);
    doc.rect(24, 24, pageWidth - 48, pageHeight - 48);

    doc.setTextColor(255, 255, 255);
    doc.setFont("helvetica", "normal");
    doc.setFontSize(14);
    doc.text("CERTIFICATE OF COMPLETION", pageWidth / 2, 80, { align: "center" });

    doc.setFont("helvetica", "bold");
    doc.setFontSize(28);
    doc.text("VetLink Training", pageWidth / 2, 115, { align: "center" });

    doc.setFont("helvetica", "normal");
    doc.setFontSize(13);
    doc.text("This is to certify that", pageWidth / 2, 170, { align: "center" });

    doc.setFont("helvetica", "bold");
    doc.setFontSize(32);
    doc.text(user.name, pageWidth / 2, 210, { align: "center" });

    doc.setFont("helvetica", "normal");
    doc.setFontSize(13);
    doc.text("has successfully completed the course", pageWidth / 2, 245, { align: "center" });

    doc.setFont("helvetica", "bold");
    doc.setFontSize(22);
    doc.text(training.title, pageWidth / 2, 285, { align: "center" });

    doc.setFont("helvetica", "normal");
    doc.setFontSize(12);
    doc.text(`Instructor: ${training.instructorName || "N/A"}`, pageWidth / 2, 320, { align: "center" });
    doc.text(`Duration: ${training.duration || "N/A"}`, pageWidth / 2, 340, { align: "center" });
    doc.text(`Completed on: ${enrollment?.completedAt || "N/A"}`, pageWidth / 2, 360, { align: "center" });
    doc.text(`Certificate ID: ${enrollmentId}`, pageWidth / 2, 380, { align: "center" });

    doc.setFont("helvetica", "bold");
    doc.setFontSize(14);
    doc.text(`Total Score: ${enrollment?.score ?? 0}/100`, pageWidth / 2, pageHeight - 60, { align: "center" });

    doc.save(`${user.name.replace(/\s+/g, "_")}_certificate.pdf`);
    toast.success("Certificate downloaded as PDF");
  };

  const shareCertificate = () => {
    const text = `I just completed "${training?.title}" on VetLink! Instructor: ${training?.instructorName}. Total Score: ${enrollment?.score ?? 0}/100 #VetLink #Training`;
    if (navigator.share) {
      navigator.share({
        title: "VetLink Certificate",
        text,
      });
    } else {
      navigator.clipboard.writeText(text);
      setShowCopiedAlert(true);
    }
  };

  return (
    <SidebarLayout>
      <div className="max-w-4xl mx-auto p-6 space-y-6">
        <div className="bg-green-50 border border-green-200 rounded-lg p-6 flex gap-4">
          <div className="flex-shrink-0">
            <Award className="h-8 w-8 text-green-600" />
          </div>
          <div>
            <h2 className="text-xl font-bold text-green-900 mb-1">Congratulations!</h2>
            <p className="text-green-800">
              You have successfully completed the training course. Your certificate of completion has been generated.
            </p>
          </div>
        </div>

        <div
          id="certificate"
          className="bg-white rounded-lg shadow-lg overflow-hidden"
        >
          <div className="relative bg-gradient-to-br from-blue-600 to-purple-600 p-12 text-white text-center min-h-96 flex flex-col items-center justify-center border-8 border-yellow-500">
            <div className="absolute top-8 left-8 w-16 h-16 border-2 border-yellow-500 rounded-full opacity-30" />
            <div className="absolute bottom-8 right-8 w-20 h-20 border-2 border-yellow-500 rounded-full opacity-30" />

            <div className="relative z-10 space-y-6 w-full">
              <Award className="h-16 w-16 mx-auto mb-4" />

              <div>
                <p className="text-lg font-light mb-2 tracking-wider">CERTIFICATE OF COMPLETION</p>
                <h1 className="text-4xl font-bold mb-4">VetLink Training</h1>
              </div>

              <div className="border-t-2 border-b-2 border-yellow-500 py-6 px-8">
                <p className="text-sm font-light mb-2">This is to certify that</p>
                <p className="text-3xl font-bold">{user?.name}</p>
                <p className="text-sm font-light mt-2">has successfully completed the course</p>
              </div>

              <div className="space-y-2">
                <h2 className="text-2xl font-semibold">{training?.title}</h2>
                <p className="text-sm">Instructor: {training?.instructorName}</p>
                <p className="text-sm">Duration: {training?.duration}</p>
              </div>

              <div className="text-sm font-light mt-4">
                <p>Completed on: {enrollment?.completedAt}</p>
                <p className="mt-2">Certificate ID: {enrollmentId}</p>
              </div>

              <div className="pt-6 border-t border-yellow-500/40 mt-6">
                <p className="text-sm font-light mb-1">Total Score</p>
                <p className="text-2xl font-bold">{enrollment?.score ?? 0}/100</p>
              </div>
            </div>
          </div>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          <button
            onClick={downloadCertificate}
            disabled={isLoading || !training}
            className="flex items-center justify-center gap-2 px-6 py-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-all font-medium disabled:opacity-50"
          >
            <Download className="h-5 w-5" />
            Download PDF
          </button>

          <button
            onClick={shareCertificate}
            className="flex items-center justify-center gap-2 px-6 py-3 border border-gray-300 rounded-lg hover:bg-gray-50 transition-all font-medium"
          >
            <Share2 className="h-5 w-5" />
            Share Certificate
          </button>

          <button
            onClick={() => navigate("/cahw/trainings")}
            className="flex items-center justify-center gap-2 px-6 py-3 bg-primary text-white rounded-lg hover:bg-primary/90 transition-all font-medium"
          >
            Continue Learning
            <ArrowRight className="h-5 w-5" />
          </button>
        </div>

        <div className="bg-white rounded-lg border border-gray-200 p-6 space-y-4">
          <h3 className="text-lg font-bold text-foreground">Course Details</h3>
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            <div>
              <p className="text-sm text-muted-foreground mb-1">Course Title</p>
              <p className="font-medium text-foreground">{training?.title}</p>
            </div>
            <div>
              <p className="text-sm text-muted-foreground mb-1">Instructor</p>
              <p className="font-medium text-foreground">{training?.instructorName}</p>
            </div>
            <div>
              <p className="text-sm text-muted-foreground mb-1">Duration</p>
              <p className="font-medium text-foreground">{training?.duration}</p>
            </div>
            <div>
              <p className="text-sm text-muted-foreground mb-1">Total Score</p>
              <p className="font-medium text-foreground">{enrollment?.score ?? 0}/100</p>
            </div>
          </div>
        </div>

        <AlertDialog open={showCopiedAlert} onOpenChange={setShowCopiedAlert}>
          <AlertDialogContent>
            <AlertDialogHeader>
              <AlertDialogTitle className="flex items-center gap-2">
                <CheckCircle className="w-5 h-5 text-green-500" />
                Copied to Clipboard
              </AlertDialogTitle>
              <AlertDialogDescription>
                Certificate details have been successfully copied to your clipboard. You can now paste and share it!
              </AlertDialogDescription>
            </AlertDialogHeader>
            <div className="flex gap-3 justify-end pt-4">
              <AlertDialogAction
                onClick={() => setShowCopiedAlert(false)}
                className="bg-green-600 hover:bg-green-700"
              >
                OK
              </AlertDialogAction>
            </div>
          </AlertDialogContent>
        </AlertDialog>
      </div>
    </SidebarLayout>
  );
}
