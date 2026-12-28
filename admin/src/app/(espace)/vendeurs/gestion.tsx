"use client";

import { AlertDialog } from "@base-ui/react/alert-dialog";
import { useState, useTransition } from "react";
import { Button } from "@/components/ui/button";
import type { Resultat } from "@/lib/vendeurs";
import { activer, reinitialiser } from "./actions";
import { MotDePasse } from "./mot-de-passe";

const PANNE = "Le serveur ne répond pas. Vérifiez la connexion Internet, puis réessayez.";

function Confirmer({
  bouton,
  titre,
  explication,
  desactive,
  onConfirmer,
}: {
  bouton: string;
  titre: string;
  explication: string;
  desactive: boolean;
  onConfirmer: () => void;
}) {
  return (
    <AlertDialog.Root>
      <AlertDialog.Trigger render={<Button variant="outline" disabled={desactive} className="h-12 px-4" />}>
        {bouton}
      </AlertDialog.Trigger>
      <AlertDialog.Portal>
        <AlertDialog.Backdrop className="fixed inset-0 z-50 bg-black/50" />
        <AlertDialog.Popup className="fixed top-1/2 left-1/2 z-50 grid w-[calc(100%-2rem)] max-w-md -translate-1/2 gap-3 rounded-lg border bg-background p-6">
          <AlertDialog.Title className="text-lg font-semibold break-words">{titre}</AlertDialog.Title>
          <AlertDialog.Description>{explication}</AlertDialog.Description>
          <div className="mt-2 flex flex-wrap justify-end gap-3">
            <AlertDialog.Close render={<Button variant="outline" className="h-12 px-4" />}>Annuler</AlertDialog.Close>
            <AlertDialog.Close render={<Button className="h-12 px-4" />} onClick={onConfirmer}>
              {bouton}
            </AlertDialog.Close>
          </div>
        </AlertDialog.Popup>
      </AlertDialog.Portal>
    </AlertDialog.Root>
  );
}

export function Gestion({ id, nom, actif }: { id: string; nom: string; actif: boolean }) {
  const [resultat, setResultat] = useState<Resultat>();
  const [enCours, demarrer] = useTransition();

  const lancer = (operation: () => Promise<Resultat | undefined>) =>
    demarrer(async () => {
      setResultat(undefined);
      const suite = await operation().catch(() => ({ erreur: PANNE }));
      demarrer(() => setResultat(suite));
    });
  const changerEtat = () =>
    lancer(async () => {
      const erreur = await activer(id, !actif);
      return erreur ? { erreur } : undefined;
    });

  return (
    <>
      <div className="flex flex-wrap gap-3">
        {actif ? (
          <>
            <Confirmer
              bouton="Réinitialiser le mot de passe"
              titre={`Réinitialiser le mot de passe de ${nom} ?`}
              explication="Son mot de passe actuel ne marchera plus et son téléphone sera déconnecté. Vous recevrez un mot de passe provisoire à lui transmettre."
              desactive={enCours}
              onConfirmer={() => lancer(() => reinitialiser(id))}
            />
            <Confirmer
              bouton="Désactiver"
              titre={`Désactiver ${nom} ?`}
              explication="Ce vendeur perd l'accès tout de suite. Son historique est conservé et vous pourrez le réactiver."
              desactive={enCours}
              onConfirmer={changerEtat}
            />
          </>
        ) : (
          <Button variant="outline" disabled={enCours} onClick={changerEtat} className="h-12 px-4">
            Réactiver
          </Button>
        )}
      </div>
      {resultat && (
        <div className="sm:col-span-2">
          {"erreur" in resultat ? (
            <p role="alert" className="text-sm font-semibold text-destructive">
              {resultat.erreur}
            </p>
          ) : (
            <MotDePasse nom={nom} valeur={resultat.motDePasse} />
          )}
        </div>
      )}
    </>
  );
}
