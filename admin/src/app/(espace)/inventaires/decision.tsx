"use client";

import { Check, RotateCcw } from "lucide-react";
import { startTransition, useActionState, useState } from "react";
import { Button } from "@/components/ui/button";
import { Liste, Texte } from "../champs";
import { BOUTON_PAGE } from "../panneau";
import { decider } from "./actions";
import { Erreur, Note } from "./chiffres";

export function Decision({
  inventaire,
  ligne,
  choix,
  recomptage,
}: {
  inventaire: string;
  ligne: string;
  /** Chaque motif possible, avec ce que sa validation changera. */
  choix: { code: string; nom: string; effet: string }[];
  /** Null quand le recomptage est déjà demandé ou proposé plus haut. */
  recomptage: boolean;
}) {
  const [etat, action, enCours] = useActionState(decider.bind(null, inventaire, ligne), {});
  const [motif, setMotif] = useState(choix[0].code);
  return (
    <form
      action={action}
      // L'envoi vide le formulaire : on garde ce qui est saisi si le serveur refuse.
      onSubmit={(e) => {
        e.preventDefault();
        const donnees = new FormData(e.currentTarget, (e.nativeEvent as SubmitEvent).submitter);
        startTransition(() => action(donnees));
      }}
      className="grid gap-3"
    >
      <div
        className="grid gap-3 md:grid-cols-2"
        onChange={(e) => {
          const champ: EventTarget = e.target;
          if (champ instanceof HTMLSelectElement) setMotif(champ.value);
        }}
      >
        <Liste nom="choix" id={`choix-${ligne}`} libelle="Motif de correction" valeur={choix[0].code} choix={choix} />
        <Texte nom="commentaire" id={`commentaire-${ligne}`} libelle="Commentaire" maxLength={200} required={false} />
      </div>
      <Note>{choix.find(({ code }) => code === motif)?.effet}</Note>
      <div className="flex flex-wrap justify-end gap-3">
        {recomptage && (
          <Button type="submit" name="geste" value="recompter" variant="outline" disabled={enCours} className={BOUTON_PAGE}>
            <RotateCcw aria-hidden />
            Demander un recomptage
          </Button>
        )}
        <Button type="submit" disabled={enCours} className={BOUTON_PAGE}>
          <Check aria-hidden />
          Valider la correction
        </Button>
      </div>
      <Erreur texte={etat.erreur} />
    </form>
  );
}
