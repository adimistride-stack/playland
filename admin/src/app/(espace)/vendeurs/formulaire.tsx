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
    <form action={action} className="grid items-end gap-4 @xl:grid-cols-2 @4xl:grid-cols-[repeat(4,minmax(0,1fr))_auto]">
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
      <Button type="submit" disabled={enCours} className="h-10 md:h-9 px-4 md:justify-self-start @xl:col-span-full @4xl:col-span-1">
        {enCours ? "Création en cours" : "Créer le vendeur"}
      </Button>
      {refus && (
        <p role="alert" className="col-span-full text-sm font-semibold text-destructive">
          {refus}
        </p>
      )}
      {saisie && resultat && "motDePasse" in resultat && (
        <div className="col-span-full">
          <MotDePasse nom={saisie.nom} valeur={resultat.motDePasse} />
        </div>
      )}
    </form>
  );
}
