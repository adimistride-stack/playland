"use client";

import { useActionState } from "react";
import { Button } from "@/components/ui/button";
import { Texte } from "../champs";
import { preparer } from "./actions";

export function FormulairePlanche() {
  const [etat, action, enCours] = useActionState(preparer, {});
  return (
    <form action={action} className="grid items-end gap-4 @xl:grid-cols-[minmax(0,1fr)_auto]">
      <Texte
        nom="nombre"
        libelle="Nombre d'étiquettes"
        valeur={etat.nombre ?? "24"}
        inputMode="numeric"
        autoComplete="off"
        maxLength={3}
      />
      <Button type="submit" disabled={enCours} className="h-10 md:h-9 px-4 md:justify-self-start">
        {enCours ? "Préparation en cours" : "Préparer les étiquettes"}
      </Button>
      {etat.erreur && (
        <p role="alert" className="col-span-full text-sm font-semibold text-destructive">
          {etat.erreur}
        </p>
      )}
      {!etat.erreur && etat.nombre && (
        <p role="status" className="col-span-full text-sm font-semibold">
          Les étiquettes sont prêtes : ouvrez leur PDF.
        </p>
      )}
    </form>
  );
}
