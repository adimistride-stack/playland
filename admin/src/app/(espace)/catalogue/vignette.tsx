import { ImageIcon } from "lucide-react";
import Image from "next/image";
import { cn } from "cn";

/** La photo du modèle dans les listes et les fiches, ou un repère quand il n'y en a pas. */
export function Vignette({ photo, className }: { photo: string | null; className?: string }) {
  return (
    <span
      className={cn(
        "flex size-10 shrink-0 items-center justify-center overflow-hidden rounded-lg border bg-muted",
        className,
      )}
    >
      {photo ? (
        <Image src={`/photos/${photo}`} alt="" width={64} height={64} unoptimized className="size-full object-contain" />
      ) : (
        <ImageIcon aria-hidden className="size-4 text-muted-foreground" />
      )}
    </span>
  );
}
