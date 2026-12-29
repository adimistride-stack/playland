"use client";

import { Pencil } from "lucide-react";
import { startTransition, useActionState, useState } from "react";
import { Button } from "@/components/ui/button";
import type { Conflit } from "@/lib/ventes";
import { Liste, Texte } from "../champs";
import { Confirmer } from "../confirmer";
import { Erreur } from "../inventaires/chiffres";
import { BOUTON_PAGE } from "../panneau";
import { traiter } from "../ventes/actions";

function Remplacer({ vente, conflit }: { vente: string; conflit: Conflit }) {
  const [etat, action, enCours] = useActionState(traiter.bind(null, vente, "remplacer", conflit.code), {});
  return (
    <form action={action} className="flex flex-wrap items-end justify-end gap-3">
      <div className="min-w-0 flex-1 basis-60">
        <Liste
          nom="nouveau"
          id={`nouveau-${vente}-${conflit.code}`}
          libelle={`Téléphone remis à la place de ${conflit.code}`}
          choix={conflit.remplacants.map((code) => ({ code, nom: code }))}
        />
      </div>
      <Button type="submit" variant="outline" disabled={enCours} className={BOUTON_PAGE}>
        Enregistrer avec ce téléphone
      </Button>
      <Erreur texte={etat.erreur} />
    </form>
  );
}

/** « Annuler avec motif » classe la vente refusée ; « Corriger la vente » l'enregistre autrement. */
export function DecisionRefusee({ vente, conflits }: { vente: string; conflits: Conflit[] }) {
  const [ouvert, setOuvert] = useState<"annuler" | "corriger" | null>(null);
  const [annulation, annuler, enAnnulation] = useActionState(traiter.bind(null, vente, "classer", null), {});
  const [retenue, retenir, enRetenue] = useActionState(traiter.bind(null, vente, "retenir", null), {});
  const basculer = (geste: "annuler" | "corriger") => setOuvert(ouvert === geste ? null : geste);
  return (
    <div className="grid gap-3">
      <div className="flex flex-wrap justify-end gap-3">
        <Button
          variant="outline"
          aria-expanded={ouvert === "annuler"}
          onClick={() => basculer("annuler")}
          className={`${BOUTON_PAGE} text-destructive`}
        >
          Annuler avec motif
        </Button>
        {conflits.length > 0 && (
          <Button aria-expanded={ouvert === "corriger"} onClick={() => basculer("corriger")} className={BOUTON_PAGE}>
            <Pencil aria-hidden />
            Corriger la vente
          </Button>
        )}
      </div>
      {ouvert === "annuler" && (
        <form action={annuler} className="flex flex-wrap items-end justify-end gap-3">
          <div className="min-w-0 flex-1 basis-60">
            <Texte
              nom="motif"
              id={`motif-${vente}`}
              libelle="Motif : ce qui a été décidé"
              valeur={annulation.valeur}
              maxLength={200}
              placeholder="Argent rendu au client"
            />
          </div>
          <Button type="submit" variant="outline" disabled={enAnnulation} className={BOUTON_PAGE}>
            Confirmer l&apos;annulation
          </Button>
          <Erreur texte={annulation.erreur} />
        </form>
      )}
      {ouvert === "corriger" && (
        <>
          {conflits
            .filter(({ remplacants }) => remplacants.length > 0)
            .map((conflit) => (
              <Remplacer key={conflit.code} vente={vente} conflit={conflit} />
            ))}
          <div className="grid justify-items-end gap-2">
            <Confirmer
              bouton="Retenir cette vente"
              titre="Retenir cette vente à la place de la première ?"
              explication="La première vente sera annulée et restera visible. Celle-ci sera enregistrée."
              desactive={enRetenue}
              onConfirmer={() => startTransition(() => retenir(new FormData()))}
            />
            <Erreur texte={retenue.erreur} />
          </div>
        </>
      )}
    </div>
  );
}
