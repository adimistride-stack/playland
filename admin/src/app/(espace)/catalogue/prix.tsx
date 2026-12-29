"use client";

import { useActionState } from "react";
import { Button } from "@/components/ui/button";
import { Liste, Texte, type Choix } from "../champs";
import { changerPrix } from "./actions";

export function FormulairePrix({ modele, devises, devise }: { modele: string; devises: Choix[]; devise: string }) {
  const [etat, action, enCours] = useActionState(changerPrix.bind(null, modele), {});
  return (
    <form action={action} className="grid items-end gap-4 @xl:grid-cols-2 @4xl:grid-cols-[repeat(2,minmax(0,1fr))_auto]">
      <Texte
        nom="montant"
        libelle="Nouveau prix"
        valeur={etat.montant}
        inputMode="decimal"
        autoComplete="off"
        maxLength={20}
      />
      <Liste nom="devise" libelle="Devise" choix={devises} valeur={etat.devise ?? devise} />
      <Button type="submit" disabled={enCours} className="h-10 md:h-9 px-4 md:justify-self-start @xl:col-span-full @4xl:col-span-1">
        {enCours ? "Enregistrement en cours" : "Enregistrer le prix"}
      </Button>
      {etat.erreur && (
        <p role="alert" className="col-span-full text-sm font-semibold text-destructive">
          {etat.erreur}
        </p>
      )}
      {etat.fait && (
        <p role="status" className="col-span-full text-sm font-semibold">
          Le prix est enregistré.
        </p>
      )}
    </form>
  );
}
