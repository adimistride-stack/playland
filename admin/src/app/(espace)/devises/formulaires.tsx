"use client";

import { useActionState } from "react";
import { Button } from "@/components/ui/button";
import { Liste, Texte, type Choix } from "../champs";
import { changerReference, changerTaux, type EtatDevise } from "./actions";

function Message({ etat, fait }: { etat: EtatDevise; fait: string }) {
  if (etat.erreur) {
    return (
      <p role="alert" className="col-span-full text-sm font-semibold text-destructive">
        {etat.erreur}
      </p>
    );
  }
  return (
    etat.fait && (
      <p role="status" className="col-span-full text-sm font-semibold">
        {fait}
      </p>
    )
  );
}

export function FormulaireTaux({ devise, taux }: { devise: string; taux?: string }) {
  const [etat, action, enCours] = useActionState(changerTaux.bind(null, devise), {});
  return (
    <form action={action} className="grid grid-cols-[minmax(0,1fr)_auto] items-end gap-3">
      <Texte
        // La clé remplace le taux affiché quand un nouveau est enregistré.
        key={taux}
        nom={`taux-${devise}`}
        libelle={`1 EUR en ${devise}`}
        valeur={etat.valeur ?? taux}
        inputMode="decimal"
        autoComplete="off"
        maxLength={20}
      />
      <Button type="submit" variant="outline" disabled={enCours} className="h-10 md:h-9 px-4 md:justify-self-start">
        Enregistrer
      </Button>
      <Message etat={etat} fait="Le taux est enregistré." />
    </form>
  );
}

export function FormulaireReference({ devises, reference }: { devises: Choix[]; reference: string }) {
  const [etat, action, enCours] = useActionState(changerReference, {});
  return (
    <form action={action} className="grid items-end gap-4 @xl:grid-cols-[minmax(0,1fr)_auto]">
      <Liste
        nom="reference"
        libelle="Les bénéfices se calculent en"
        choix={devises}
        valeur={etat.valeur ?? reference}
      />
      <Button type="submit" disabled={enCours} className="h-10 md:h-9 px-4 md:justify-self-start">
        Enregistrer
      </Button>
      <Message etat={etat} fait="La devise de référence est enregistrée." />
    </form>
  );
}
