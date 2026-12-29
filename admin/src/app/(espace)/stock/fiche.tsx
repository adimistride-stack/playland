"use client";

import { useActionState } from "react";
import { Button } from "@/components/ui/button";
import type { Fiche, PrixUnite } from "@/lib/stock";
import { Liste, Texte, type Choix } from "../champs";
import { enregistrerFiche } from "./actions";

/** Ce qui distingue ce téléphone d'occasion des autres du même modèle. */
export function FicheTelephone({
  code,
  fiche,
  prix,
  devises,
}: {
  code: string;
  fiche?: Fiche;
  prix?: PrixUnite;
  devises: Choix[];
}) {
  const [message, enregistrer, enCours] = useActionState(enregistrerFiche.bind(null, code), null);
  return (
    <form action={enregistrer} className="grid gap-2 pt-2">
      <div className="grid grid-cols-[6rem_1fr] gap-2">
        <Texte
          nom="batterie"
          id={`batterie-${code}`}
          libelle="Batterie %"
          type="number"
          min={0}
          max={100}
          valeur={fiche?.batterie?.toString()}
          required={false}
        />
        <Texte nom="etat" id={`etat-${code}`} libelle="État" valeur={fiche?.etat ?? ""} required={false} />
      </div>
      <div className="grid grid-cols-[1fr_6rem] gap-2">
        <Texte
          nom="prix"
          id={`prix-${code}`}
          libelle="Prix de vente de ce téléphone"
          inputMode="decimal"
          placeholder="Celui du modèle"
          valeur={prix?.montant.toString()}
          required={false}
        />
        <Liste nom="devise" id={`devise-${code}`} libelle="Devise" choix={devises} valeur={prix?.devise ?? "XAF"} />
      </div>
      <Texte
        nom="remarque"
        id={`remarque-${code}`}
        libelle="Remarque (cachée aux vendeurs)"
        valeur={fiche?.remarque ?? ""}
        maxLength={500}
        required={false}
      />
      <div className="flex items-center gap-3">
        <Button type="submit" disabled={enCours} className="h-10 px-4 md:h-9">
          Enregistrer
        </Button>
        <p role="status" className="text-sm">
          {message}
        </p>
      </div>
    </form>
  );
}
