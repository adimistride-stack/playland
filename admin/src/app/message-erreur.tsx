import { cn } from "cn";

/** Le cadre commun des pages d'erreur : une icône, un titre, une phrase, puis quoi faire. */
export function MessageErreur({
  Icone,
  titre,
  texte,
  className,
  children,
}: {
  Icone: React.ComponentType<React.SVGProps<SVGSVGElement>>;
  titre: string;
  texte: string;
  className?: string;
  children: React.ReactNode;
}) {
  return (
    <div role="alert" className={cn("mx-auto grid w-full max-w-md justify-items-center gap-3 rounded-xl border bg-card p-8 text-center shadow-xs", className)}>
      <span className="flex size-16 items-center justify-center rounded-full bg-accent text-accent-foreground">
        <Icone aria-hidden className="size-8" />
      </span>
      <h1 className="text-xl font-bold">{titre}</h1>
      <p className="text-muted-foreground">{texte}</p>
      <div className="mt-2 flex w-full flex-wrap justify-center gap-3 *:flex-1">{children}</div>
    </div>
  );
}
