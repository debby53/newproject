import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";
import { cn } from "@/lib/utils";
import { LucideIcon } from "lucide-react";
import type { ReactNode } from "react";

export interface CustomAlertProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  title: string;
  description: string;
  children?: ReactNode;
  icon?: LucideIcon;
  iconColor?: string;
  actionLabel?: string;
  actionColor?: string;
  onAction?: () => void;
  cancelLabel?: string;
  showCancel?: boolean;
}

export function CustomAlert({
  open,
  onOpenChange,
  title,
  description,
  children,
  icon: Icon,
  iconColor = "text-blue-500",
  actionLabel = "OK",
  actionColor = "bg-blue-600 hover:bg-blue-700",
  onAction,
  cancelLabel = "Cancel",
  showCancel = false,
}: CustomAlertProps) {
  return (
    <AlertDialog open={open} onOpenChange={onOpenChange}>
      <AlertDialogContent className="overflow-hidden border border-border/70 bg-background p-0 shadow-[0_28px_90px_rgba(15,23,42,0.25)] sm:max-w-lg">
        <div className="h-1 w-full bg-gradient-to-r from-primary via-sky-500 to-emerald-400" />
        <div className="p-6 sm:p-7">
          <AlertDialogHeader className="space-y-4 text-left">
            <div className="flex items-start gap-4">
              {Icon ? (
                <div className={cn("flex h-12 w-12 shrink-0 items-center justify-center rounded-2xl bg-muted", iconColor)}>
                  <Icon className="h-6 w-6" />
                </div>
              ) : null}
              <div className="space-y-1">
                <AlertDialogTitle className="text-xl font-semibold tracking-tight text-foreground">
                  {title}
                </AlertDialogTitle>
                <AlertDialogDescription className="text-sm leading-6 text-muted-foreground">
                  {description}
                </AlertDialogDescription>
              </div>
            </div>
          </AlertDialogHeader>

          {children ? <div className="mt-5">{children}</div> : null}

          <div className="mt-6 flex flex-col-reverse gap-3 sm:flex-row sm:justify-end">
            {showCancel && (
              <AlertDialogCancel className="mt-0 border-border/70 bg-background/80 hover:bg-muted">
                {cancelLabel}
              </AlertDialogCancel>
            )}
            <AlertDialogAction
              onClick={() => {
                onAction?.();
                onOpenChange(false);
              }}
              className={cn(
                "shadow-sm",
                actionColor,
              )}
            >
              {actionLabel}
            </AlertDialogAction>
          </div>
        </div>
      </AlertDialogContent>
    </AlertDialog>
  );
}
