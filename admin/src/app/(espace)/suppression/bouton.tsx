"use client";

import { Trash2 } from "lucide-react";
import { useState, useTransition } from "react";
import { Confirmer } from "../confirmer";
import type { Quoi } from "@/lib/suppression";
import { supprimerElement } from "./actions";

type Props = { quoi: Quoi; id: string; nom: string; reduit?: boolean };

export function Supprimer({ quoi, id, nom, reduit }: Props) {
  const [erreur, setErreur] = useState<string | null>(null);
  const [enCours, demarrer] = useTransition();
  return (
    <div className="grid justify-items-end gap-1">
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
      {erreur && (
        <p role="alert" className="text-sm font-semibold text-destructive">
          {erreur}
        </p>
      )}
    </div>
  );
}
