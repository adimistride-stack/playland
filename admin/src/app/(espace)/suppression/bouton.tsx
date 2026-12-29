"use client";

import { AlertDialog } from "@base-ui/react/alert-dialog";
import { CircleAlert, Trash2 } from "lucide-react";
import { useState, useTransition } from "react";
import { Button } from "@/components/ui/button";
import { Confirmer } from "../confirmer";
import type { Quoi } from "@/lib/suppression";
import { supprimerElement } from "./actions";

type Props = { quoi: Quoi; id: string; nom: string; reduit?: boolean };

export function Supprimer({ quoi, id, nom, reduit }: Props) {
  const [erreur, setErreur] = useState<string | null>(null);
  const [enCours, demarrer] = useTransition();
  return (
    <>
      <Confirmer
        bouton="Supprimer"
        icone={<Trash2 aria-hidden />}
        titre={`Supprimer ${nom} ?`}
        explication="S'il n'a jamais servi, il disparaît pour de bon. Sinon il est retiré des listes et les anciennes ventes sont conservées."
        desactive={enCours}
        reduit={reduit}
        className={reduit ? "size-9 flex-none px-0 text-destructive md:flex-none" : "gap-2 font-semibold text-destructive"}
        onConfirmer={() =>
          demarrer(async () => {
            setErreur(null);
            const message = await supprimerElement(quoi, id).catch(() => "Le serveur ne répond pas. Réessayez.");
            demarrer(() => setErreur(message));
          })
        }
      />
      {/* Le refus s'explique dans une fenêtre : dans une colonne de liste, il serait illisible. */}
      <AlertDialog.Root open={erreur !== null} onOpenChange={(ouvert) => !ouvert && setErreur(null)}>
        <AlertDialog.Portal>
          <AlertDialog.Backdrop className="fixed inset-0 z-50 bg-black/50" />
          <AlertDialog.Popup className="fixed top-1/2 left-1/2 z-50 grid w-[calc(100%-2rem)] max-w-sm -translate-1/2 justify-items-center gap-3 rounded-xl border bg-card p-6 text-center">
            <span className="flex size-14 items-center justify-center rounded-full bg-destructive/10 text-destructive">
              <CircleAlert aria-hidden className="size-7" />
            </span>
            <AlertDialog.Title className="text-lg font-semibold break-words">
              Impossible de supprimer {nom}
            </AlertDialog.Title>
            <AlertDialog.Description className="text-muted-foreground">{erreur}</AlertDialog.Description>
            <AlertDialog.Close render={<Button className="mt-2 h-10 w-full md:h-9" />}>Compris</AlertDialog.Close>
          </AlertDialog.Popup>
        </AlertDialog.Portal>
      </AlertDialog.Root>
    </>
  );
}
