import { cn } from "cn";
import { Smartphone } from "lucide-react";

export function Panneau({ titre, className, children }: { titre?: string; className?: string; children: React.ReactNode }) {
  return (
    <section className={cn("@container min-w-0 rounded-xl border bg-card p-4 shadow-xs", className)}>
      {titre && <h2 className="mb-3 text-lg font-semibold">{titre}</h2>}
      {children}
    </section>
  );
}

/** Une case cliquable, dans `Cartes`. */
export const CASE =
  "block h-full rounded-lg border bg-card p-3 outline-none hover:border-input hover:bg-muted focus-visible:ring-3 focus-visible:ring-ring/50";

/*
 * Aucun trou entre les blocs (ADR-030) : côte à côte, ils finissent à la même hauteur, et le
 * dernier de chaque colonne prend la place qui reste.
 */

/** Deux colonnes sur grand écran, une seule sinon. */
export function Colonnes({ children }: { children: React.ReactNode }) {
  return <div className="mt-4 grid gap-4 xl:grid-cols-2">{children}</div>;
}

export function Colonne({ children }: { children: React.ReactNode }) {
  return <div className="flex min-w-0 flex-col gap-4 *:last:grow">{children}</div>;
}

/** Autant de blocs par ligne que l'écran en contient ; chaque ligne remplit toute la largeur. */
export function Rangee({ children }: { children: React.ReactNode }) {
  return <div className="mt-4 flex flex-wrap gap-4 *:min-w-0 *:grow *:basis-88">{children}</div>;
}

/* Les éléments communs aux planches de la maquette. */

export const TEINTES = {
  vert: "bg-accent text-accent-foreground",
  bleu: "bg-[#eaf3ff] text-[#286bce] dark:bg-[#16304d] dark:text-[#8dbcf5]",
  orange: "bg-[#ffefdf] text-[#bc590b] dark:bg-[#43290f] dark:text-[#f5b375]",
  ambre: "bg-[#fff5db] text-[#b87a06] dark:bg-[#3d3010] dark:text-[#f0c55c]",
  ardoise: "bg-[#eceefe] text-[#4f5fc4] dark:bg-[#252b52] dark:text-[#b3bcf5]",
  rouge: "bg-[#fdeaea] text-[#c4343c] dark:bg-[#4a2125] dark:text-[#f2a0a5]",
};
export type Teinte = keyof typeof TEINTES;

export const CADRE = "min-w-0 rounded-xl border bg-card shadow-xs";
export const BOUTON_PAGE = "h-10 gap-2 px-4 font-semibold md:h-9";
export const EN_TETE_TABLE = "bg-muted text-left text-xs text-muted-foreground";

export function Pastille({ Icone, teinte }: { Icone: React.ElementType; teinte: Teinte }) {
  return (
    <span className={cn("flex size-9 shrink-0 items-center justify-center rounded-lg", TEINTES[teinte])}>
      <Icone aria-hidden className="size-5" />
    </span>
  );
}

export function Badge({ teinte, children }: { teinte: Teinte; children: React.ReactNode }) {
  return (
    <span className={cn("inline-block rounded-md px-2 py-0.5 text-xs font-semibold whitespace-nowrap", TEINTES[teinte])}>
      {children}
    </span>
  );
}

/** La photo du modèle, ou une icône tant qu'il n'y en a pas. */
export function Vignette({ photo }: { photo?: string | null }) {
  return photo ? (
    // La photo passe par Next, avec les droits du compte connecté : pas d'optimisation possible.
    // eslint-disable-next-line @next/next/no-img-element
    <img src={`/photos/${photo}`} alt="" className="size-9 shrink-0 rounded-lg bg-muted object-contain" />
  ) : (
    <span className="flex size-9 shrink-0 items-center justify-center rounded-lg bg-muted">
      <Smartphone aria-hidden className="size-4 text-muted-foreground" />
    </span>
  );
}
