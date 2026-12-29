"use client";

import { useActionState } from "react";
import { Button } from "@/components/ui/button";
import { Liste, Texte, type Choix } from "../champs";
import { creer } from "./actions";
import { MotDePasse } from "./mot-de-passe";

export function Formulaire({ points }: { points: Choix[] }) {
  const [{ resultat, saisie }, action, enCours] = useActionState(creer, {});
  const refus = resultat && "erreur" in resultat ? resultat.erreur : undefined;
  const aCorriger = refus ? saisie : undefined;
  return (
    <form action={action} className="grid gap-4">
      <Texte nom="nom" libelle="Nom complet" valeur={aCorriger?.nom} autoComplete="off" />
      <Texte nom="email" libelle="E-mail" valeur={aCorriger?.email} type="email" autoComplete="off" maxLength={254} />
      <Liste nom="point-de-vente" libelle="Point de vente" choix={points} valeur={aCorriger?.pointDeVente} />
      <Button type="submit" disabled={enCours} className="h-10 px-4 md:h-9">
        {enCours ? "Création en cours" : "Créer le vendeur"}
      </Button>
      {refus && (
        <p role="alert" className="text-sm font-semibold text-destructive">
          {refus}
        </p>
      )}
      {saisie && resultat && "motDePasse" in resultat && <MotDePasse nom={saisie.nom} valeur={resultat.motDePasse} />}
    </form>
  );
}
