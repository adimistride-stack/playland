"use client";

import { startTransition, useActionState } from "react";
import { Button } from "@/components/ui/button";
import type { Conflit } from "@/lib/ventes";
import { Liste, Texte } from "../champs";
import { Confirmer } from "../confirmer";
import { changerDelai, repondre, traiter } from "./actions";

const BOUTON = "h-10 md:h-9 px-4";

function Erreur({ texte }: { texte?: string }) {
  return (
    texte && (
      <p role="alert" className="text-sm font-semibold text-destructive">
        {texte}
      </p>
    )
  );
}

export function ReponsePrix({ ligne }: { ligne: string }) {
  const [etat, action, enCours] = useActionState(repondre.bind(null, ligne), {});
  return (
    <form action={action} className="grid gap-2">
      <Texte
        nom="reponse"
        id={`reponse-${ligne}`}
        libelle="Réponse au vendeur (facultative)"
        valeur={etat.valeur}
        maxLength={200}
        required={false}
      />
      <div className="flex flex-wrap gap-2">
        <Button type="submit" name="choix" value="confirmer" disabled={enCours} className={BOUTON}>
          Confirmer
        </Button>
        <Button type="submit" name="choix" value="contester" variant="outline" disabled={enCours} className={BOUTON}>
          Contester
        </Button>
      </div>
      <Erreur texte={etat.erreur} />
    </form>
  );
}

function Remplacer({ vente, conflit }: { vente: string; conflit: Conflit }) {
  const [etat, action, enCours] = useActionState(traiter.bind(null, vente, "remplacer", conflit.code), {});
  return (
    <form action={action} className="grid gap-2">
      <Liste
        nom="nouveau"
        id={`nouveau-${vente}-${conflit.code}`}
        libelle={`Téléphone remis à la place de ${conflit.code}`}
        choix={conflit.remplacants.map((code) => ({ code, nom: code }))}
      />
      <Button type="submit" variant="outline" disabled={enCours} className={`${BOUTON} md:justify-self-start`}>
        Enregistrer avec ce téléphone
      </Button>
      <Erreur texte={etat.erreur} />
    </form>
  );
}

export function TraiterRefusee({ vente, conflits }: { vente: string; conflits: Conflit[] }) {
  const [classement, classer, enClassement] = useActionState(traiter.bind(null, vente, "classer", null), {});
  const [retenue, retenir, enRetenue] = useActionState(traiter.bind(null, vente, "retenir", null), {});
  return (
    <div className="grid gap-3">
      {conflits
        .filter(({ remplacants }) => remplacants.length > 0)
        .map((conflit) => (
          <Remplacer key={conflit.code} vente={vente} conflit={conflit} />
        ))}
      {conflits.length > 0 && (
        <div className="grid justify-items-start gap-2">
          <Confirmer
            bouton="Retenir cette vente"
            titre="Retenir cette vente à la place de la première ?"
            explication="La première vente sera annulée et restera visible. Celle-ci sera enregistrée."
            desactive={enRetenue}
            onConfirmer={() => startTransition(() => retenir(new FormData()))}
          />
          <Erreur texte={retenue.erreur} />
        </div>
      )}
      <form action={classer} className="grid gap-2">
        <Texte
          nom="motif"
          id={`motif-${vente}`}
          libelle="Ou classer : ce qui a été décidé"
          valeur={classement.valeur}
          maxLength={200}
          placeholder="Argent rendu au client"
        />
        <Button type="submit" variant="outline" disabled={enClassement} className={`${BOUTON} md:justify-self-start`}>
          Classer
        </Button>
        <Erreur texte={classement.erreur} />
      </form>
    </div>
  );
}

export function FormulaireDelai({ minutes }: { minutes: number }) {
  const [etat, action, enCours] = useActionState(changerDelai, {});
  return (
    <form action={action} className="flex flex-wrap items-end gap-3">
      <Texte
        key={minutes}
        nom="delai"
        libelle="Minutes pour annuler une vente"
        valeur={etat.valeur ?? String(minutes)}
        inputMode="numeric"
        autoComplete="off"
        maxLength={4}
      />
      <Button type="submit" variant="outline" disabled={enCours} className={BOUTON}>
        Enregistrer
      </Button>
      <div className="w-full">
        <Erreur texte={etat.erreur} />
        {etat.fait && (
          <p role="status" className="text-sm font-semibold">
            Le délai est enregistré.
          </p>
        )}
      </div>
    </form>
  );
}
