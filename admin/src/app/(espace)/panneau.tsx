import { cn } from "cn";

export function Panneau({ titre, className, children }: { titre?: string; className?: string; children: React.ReactNode }) {
  return (
    <section className={cn("@container min-w-0 rounded-lg border bg-card p-4", className)}>
      {titre && <h2 className="mb-3 text-lg font-semibold">{titre}</h2>}
      {children}
    </section>
  );
}

/** Une case cliquable, dans `Cartes`. */
export const CASE =
  "block h-full rounded-lg border bg-card p-3 outline-none hover:border-input hover:bg-muted focus-visible:ring-3 focus-visible:ring-ring/50";

/** Des cases de largeur lisible, autant par rangée que l'écran en contient. */
export function Cartes({ children }: { children: React.ReactNode }) {
  return <ul className="grid grid-cols-[repeat(auto-fill,minmax(min(100%,20rem),1fr))] gap-3">{children}</ul>;
}

export function Carte({ children }: { children: React.ReactNode }) {
  return <li className="grid min-w-0 content-between gap-3 rounded-lg border bg-card p-3">{children}</li>;
}

/** La liste, et à sa droite sur grand écran le formulaire qui l'alimente. */
export function AvecFormulaire({ children }: { children: React.ReactNode }) {
  return <div className="mt-4 grid items-start gap-4 xl:grid-cols-[minmax(0,1fr)_24rem]">{children}</div>;
}

/** Deux colonnes de panneaux sur grand écran, une seule sinon. */
export function Colonnes({ children }: { children: React.ReactNode }) {
  return <div className="mt-4 grid items-start gap-4 xl:grid-cols-2">{children}</div>;
}
