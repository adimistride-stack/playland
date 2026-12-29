"use client";

import { cn } from "cn";
import { Check, ReceiptText } from "lucide-react";
import { useActionState } from "react";
import { Button, buttonVariants } from "@/components/ui/button";
import { Texte } from "../champs";
import { Erreur } from "../inventaires/chiffres";
import { BOUTON_PAGE } from "../panneau";
import { repondre } from "./actions";

export function Reponse({ versement, recu }: { versement: string; recu: boolean }) {
  const [etat, action, enCours] = useActionState(repondre.bind(null, versement), {});
  const contour = cn(buttonVariants({ variant: "outline" }), BOUTON_PAGE);
  return (
    <div className="grid gap-3">
      <form action={action} className="flex flex-wrap justify-end gap-3">
        {recu ? (
          <a href={`/photos/recus/${versement}`} target="_blank" className={contour}>
            <ReceiptText aria-hidden />
            Consulter le reçu
          </a>
        ) : (
          <Button variant="outline" disabled title="Aucun reçu joint" className={BOUTON_PAGE}>
            <ReceiptText aria-hidden />
            Consulter le reçu
          </Button>
        )}
        <Button type="submit" name="choix" value="confirmer" disabled={enCours} className={BOUTON_PAGE}>
          <Check aria-hidden />
          Confirmer la réception
        </Button>
      </form>
      <details className="text-sm">
        <summary className="cursor-pointer text-right text-muted-foreground">Refuser ce versement</summary>
        <form action={action} className="mt-2 flex flex-wrap items-end justify-end gap-3">
          <div className="min-w-0 flex-1 basis-60">
            <Texte nom="motif" id={`motif-${versement}`} libelle="Motif du refus" valeur={etat.motif} maxLength={200} />
          </div>
          <Button type="submit" name="choix" value="refuser" variant="outline" disabled={enCours} className={BOUTON_PAGE}>
            Refuser
          </Button>
        </form>
      </details>
      <Erreur texte={etat.erreur} />
    </div>
  );
}
