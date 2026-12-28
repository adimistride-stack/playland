import { cn } from "cn";

export function Panneau({ titre, className, children }: { titre?: string; className?: string; children: React.ReactNode }) {
  return (
    <section className={cn("@container min-w-0 rounded-lg border bg-card p-4", className)}>
      {titre && <h2 className="mb-3 text-lg font-semibold">{titre}</h2>}
      {children}
    </section>
  );
}

/** Des cartes qui se partagent toute la largeur, quel que soit leur nombre. */
export function Cartes({ children }: { children: React.ReactNode }) {
  return <ul className="grid grid-cols-[repeat(auto-fit,minmax(min(100%,22rem),1fr))] gap-4">{children}</ul>;
}

export function Carte({ children }: { children: React.ReactNode }) {
  return <li className="grid min-w-0 content-between gap-4 rounded-lg border bg-card p-4">{children}</li>;
}
