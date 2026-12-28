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
    <form action={action} className="grid max-w-2xl gap-5 sm:grid-cols-2">
      <Texte nom="nom" libelle="Nom" valeur={aCorriger?.nom} autoComplete="off" />
      <Texte
        nom="telephone"
        libelle="Téléphone, avec l'indicatif"
        valeur={aCorriger?.telephone}
        type="tel"
        autoComplete="off"
        placeholder="+237 6 00 00 00 00"
      />
      <Texte
        nom="email"
        libelle="E-mail (facultatif)"
        valeur={aCorriger?.email}
        type="email"
        autoComplete="off"
        maxLength={254}
        required={false}
      />
      <Liste nom="point-de-vente" libelle="Point de vente" choix={points} valeur={aCorriger?.pointDeVente} />
      <div className="grid gap-3 sm:col-span-2 sm:justify-items-start">
        {refus && (
          <p role="alert" className="text-sm font-semibold text-destructive">
            {refus}
          </p>
        )}
        {saisie && resultat && "motDePasse" in resultat && <MotDePasse nom={saisie.nom} valeur={resultat.motDePasse} />}
        <Button type="submit" disabled={enCours} className="h-12 px-6 text-base">
          {enCours ? "Création en cours" : "Créer le vendeur"}
        </Button>
      </div>
    </form>
  );
}
