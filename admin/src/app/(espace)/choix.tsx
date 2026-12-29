"use client";

import { useActionState } from "react";
import { Button } from "@/components/ui/button";

export type EtatChoix = { erreur?: string };

/** Des boutons qui répondent chacun à la même question. Le premier est le choix courant. */
export function Choix({
  action,
  choix,
}: {
  action: (etat: EtatChoix, formulaire: FormData) => Promise<EtatChoix>;
  choix: { code: string; nom: string }[];
}) {
  const [etat, repondre, enCours] = useActionState(action, {});
  return (
    <form action={repondre} className="grid gap-2">
      <div className="flex flex-wrap gap-2">
        {choix.map(({ code, nom }, rang) => (
          <Button
            key={code}
            type="submit"
            name="choix"
            value={code}
            variant={rang === 0 ? "default" : "outline"}
            disabled={enCours}
            className="h-10 px-4 md:h-9"
          >
            {nom}
          </Button>
        ))}
      </div>
      {etat.erreur && (
        <p role="alert" className="text-sm font-semibold text-destructive">
          {etat.erreur}
        </p>
      )}
    </form>
  );
}
