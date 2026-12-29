"use client";

import { Search } from "lucide-react";
import Form from "next/form";

export const CHOIX =
  "h-9 min-w-0 rounded-lg border border-input bg-card px-2.5 text-base outline-none focus-visible:border-ring focus-visible:ring-3 focus-visible:ring-ring/50 md:text-sm";

/** La barre au-dessus d'une liste : un choix s'applique dès qu'on le fait, la recherche avec Entrée. */
export function BarreListe({
  action,
  recherche,
  invite,
  caches = {},
  children,
}: {
  action: string;
  recherche: string;
  invite: string;
  caches?: Record<string, string>;
  children: React.ReactNode;
}) {
  return (
    <Form
      action={action}
      role="search"
      scroll={false}
      onChange={(evenement) => {
        const champ = evenement.target as unknown as HTMLInputElement;
        if (champ.type !== "search") evenement.currentTarget.requestSubmit();
      }}
      className="flex flex-wrap gap-2 p-3 sm:p-4"
    >
      {Object.entries(caches).map(([nom, valeur]) => valeur && <input key={nom} type="hidden" name={nom} value={valeur} />)}
      <div className="relative min-w-52 flex-1">
        <Search aria-hidden className="absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground" />
        <input
          // La clé vide le champ quand la recherche est effacée.
          key={recherche}
          type="search"
          name="q"
          defaultValue={recherche}
          aria-label={invite}
          placeholder={invite}
          className={`${CHOIX} w-full pl-9`}
        />
      </div>
      {children}
    </Form>
  );
}
