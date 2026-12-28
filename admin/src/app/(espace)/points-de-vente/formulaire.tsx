"use client";

import { useActionState } from "react";
import { Button } from "@/components/ui/button";
import { Liste, Texte, type Choix } from "../champs";
import { creer } from "./actions";

export function Formulaire({ pays, devises }: { pays: Choix[]; devises: Choix[] }) {
  const [etat, action, enCours] = useActionState(creer, {});
  return (
    <form action={action} className="grid max-w-2xl gap-5 sm:grid-cols-2">
      <Texte nom="nom" libelle="Nom" valeur={etat.saisie?.nom} />
      <Texte nom="ville" libelle="Ville" valeur={etat.saisie?.ville} />
      <Liste nom="pays" libelle="Pays" choix={pays} valeur={etat.saisie?.pays} />
      <Liste nom="devise" libelle="Devise locale" choix={devises} valeur={etat.saisie?.devise} />
      <div className="grid gap-3 sm:col-span-2 sm:justify-items-start">
        {etat.erreur && (
          <p role="alert" className="text-sm font-semibold text-destructive">
            {etat.erreur}
          </p>
        )}
        {etat.cree && (
          <p role="status" className="text-sm font-semibold">
            {etat.cree} est créé.
          </p>
        )}
        <Button type="submit" disabled={enCours} className="h-12 px-6 text-base">
          {enCours ? "Création en cours" : "Créer le point de vente"}
        </Button>
      </div>
    </form>
  );
}
