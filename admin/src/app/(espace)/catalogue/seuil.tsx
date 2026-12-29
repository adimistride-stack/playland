"use client";

import { useActionState } from "react";
import { Button } from "@/components/ui/button";
import { Texte } from "../champs";
import { changerSeuil } from "./actions";

export function FormulaireSeuil({ modele, seuil }: { modele: string; seuil: number | null }) {
  const [etat, action, enCours] = useActionState(changerSeuil.bind(null, modele), {});
  return (
    <form action={action} className="flex flex-wrap items-end gap-3">
      <Texte
        key={seuil}
        nom="seuil"
        libelle="Alerter quand une boutique en a moins de"
        valeur={etat.valeur ?? String(seuil ?? "")}
        inputMode="numeric"
        autoComplete="off"
        maxLength={6}
        required={false}
      />
      <Button type="submit" variant="outline" disabled={enCours} className="h-10 md:h-9 px-4">
        Enregistrer le seuil
      </Button>
      <p className="w-full text-sm text-muted-foreground">Laissez vide pour ne pas être alerté.</p>
      {etat.erreur && (
        <p role="alert" className="w-full text-sm font-semibold text-destructive">
          {etat.erreur}
        </p>
      )}
      {etat.fait && (
        <p role="status" className="w-full text-sm font-semibold">
          Le seuil est enregistré.
        </p>
      )}
    </form>
  );
}
