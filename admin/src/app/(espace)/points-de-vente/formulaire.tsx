"use client";

import { useActionState } from "react";
import { Button } from "@/components/ui/button";
import { Liste, Texte, type Choix } from "../champs";
import { creer } from "./actions";

export function Formulaire({ pays, devises }: { pays: Choix[]; devises: Choix[] }) {
  const [etat, action, enCours] = useActionState(creer, {});
  return (
    <form action={action} className="grid items-end gap-4 @xl:grid-cols-2 @4xl:grid-cols-[repeat(4,minmax(0,1fr))_auto]">
      <Texte nom="nom" libelle="Nom" valeur={etat.saisie?.nom} />
      <Texte nom="ville" libelle="Ville" valeur={etat.saisie?.ville} />
      <Liste nom="pays" libelle="Pays" choix={pays} valeur={etat.saisie?.pays} />
      <Liste nom="devise" libelle="Devise locale" choix={devises} valeur={etat.saisie?.devise} />
      <Button type="submit" disabled={enCours} className="h-10 md:h-9 px-4 md:justify-self-start @xl:col-span-full @4xl:col-span-1">
        {enCours ? "Création en cours" : "Créer le point de vente"}
      </Button>
      {etat.erreur && (
        <p role="alert" className="col-span-full text-sm font-semibold text-destructive">
          {etat.erreur}
        </p>
      )}
      {etat.cree && (
        <p role="status" className="col-span-full text-sm font-semibold">
          {etat.cree} est créé.
        </p>
      )}
    </form>
  );
}
