"use client";

import { useActionState } from "react";
import { Button } from "@/components/ui/button";
import { Texte } from "../champs";
import { repondre } from "./actions";

export function Reponse({ versement }: { versement: string }) {
  const [etat, action, enCours] = useActionState(repondre.bind(null, versement), {});
  return (
    <form action={action} className="grid gap-2">
      <Texte
        nom="motif"
        id={`motif-${versement}`}
        libelle="Motif (pour refuser)"
        valeur={etat.motif}
        maxLength={200}
        required={false}
      />
      <div className="flex flex-wrap gap-2">
        <Button type="submit" name="choix" value="confirmer" disabled={enCours} className="h-10 px-4 md:h-9">
          Argent reçu
        </Button>
        <Button type="submit" name="choix" value="refuser" variant="outline" disabled={enCours} className="h-10 px-4 md:h-9">
          Refuser
        </Button>
      </div>
      {etat.erreur && (
        <p role="alert" className="text-sm font-semibold text-destructive">
          {etat.erreur}
        </p>
      )}
    </form>
  );
}
