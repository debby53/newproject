import { useEffect, useState, type FormEvent } from "react";
import { CheckCircle2, ClipboardCheck } from "lucide-react";

import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";

interface CaseCompletionDialogProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  caseId?: number | null;
  caseTitle?: string;
  isSubmitting?: boolean;
  onSubmit: (data: {
    diagnosis: string;
    treatment: string;
    resolution?: string;
  }) => Promise<void> | void;
}

export default function CaseCompletionDialog({
  open,
  onOpenChange,
  caseId,
  caseTitle,
  isSubmitting = false,
  onSubmit,
}: CaseCompletionDialogProps) {
  const [diagnosis, setDiagnosis] = useState("");
  const [treatment, setTreatment] = useState("");
  const [resolution, setResolution] = useState("");

  useEffect(() => {
    if (open) {
      setDiagnosis("");
      setTreatment("");
      setResolution("");
    }
  }, [open]);

  const handleSubmit = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (!diagnosis.trim() || !treatment.trim()) {
      return;
    }

    await onSubmit({
      diagnosis: diagnosis.trim(),
      treatment: treatment.trim(),
      resolution: resolution.trim() || undefined,
    });
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="overflow-hidden border border-border/70 p-0 shadow-[0_28px_90px_rgba(15,23,42,0.25)] sm:max-w-2xl">
        <div className="h-1 w-full bg-gradient-to-r from-emerald-500 via-primary to-sky-500" />
        <form onSubmit={handleSubmit} className="p-6 sm:p-7">
          <DialogHeader className="space-y-4 text-left">
            <div className="flex items-start gap-4">
              <div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-2xl bg-emerald-50 text-emerald-600">
                <ClipboardCheck className="h-6 w-6" />
              </div>
              <div className="space-y-1">
                <DialogTitle className="text-xl font-semibold tracking-tight text-foreground">
                  Mark Case as Completed
                </DialogTitle>
                <DialogDescription className="text-sm leading-6 text-muted-foreground">
                  {caseTitle ? `Add the final clinical details for case #${caseId} - ${caseTitle}.` : `Add the final clinical details for case #${caseId}.`}
                </DialogDescription>
              </div>
            </div>
          </DialogHeader>

          <div className="mt-6 grid gap-5">
            <div className="space-y-2">
              <Label htmlFor="case-diagnosis">Diagnosis</Label>
              <Input
                id="case-diagnosis"
                value={diagnosis}
                onChange={(event) => setDiagnosis(event.target.value)}
                placeholder="Enter diagnosis"
                className="h-11"
                disabled={isSubmitting}
                autoFocus
              />
            </div>

            <div className="space-y-2">
              <Label htmlFor="case-treatment">Treatment</Label>
              <Textarea
                id="case-treatment"
                value={treatment}
                onChange={(event) => setTreatment(event.target.value)}
                placeholder="Describe the treatment provided"
                className="min-h-[110px] resize-none"
                disabled={isSubmitting}
              />
            </div>

            <div className="space-y-2">
              <Label htmlFor="case-resolution">Resolution Notes</Label>
              <Textarea
                id="case-resolution"
                value={resolution}
                onChange={(event) => setResolution(event.target.value)}
                placeholder="Optional notes about the outcome"
                className="min-h-[90px] resize-none"
                disabled={isSubmitting}
              />
            </div>
          </div>

          <DialogFooter className="mt-6 flex flex-col-reverse gap-3 sm:flex-row sm:justify-end">
            <Button
              type="button"
              variant="outline"
              onClick={() => onOpenChange(false)}
              disabled={isSubmitting}
              className="border-border/70 bg-background/80 hover:bg-muted"
            >
              Cancel
            </Button>
            <Button
              type="submit"
              disabled={isSubmitting || !diagnosis.trim() || !treatment.trim()}
              className="gap-2 bg-emerald-600 text-white hover:bg-emerald-700"
            >
              {isSubmitting ? "Saving..." : "Complete Case"}
              <CheckCircle2 className="h-4 w-4" />
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
