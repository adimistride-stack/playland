"use client";

import { useState, useTransition } from "react";
import { Button } from "@/components/ui/button";
import type { Resultat } from "@/lib/vendeurs";
import { Confirmer } from "../confirmer";
import { activer, reinitialiser } from "./actions";
import { MotDePasse } from "./mot-de-passe";

const PANNE = "Le serveur ne répond pas. Vérifiez la connexion Internet, puis réessayez.";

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
      <div className="flex flex-wrap gap-2">
        {actif ? (
          <>
            <Confirmer
              bouton="Nouveau mot de passe"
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
          <Button variant="outline" disabled={enCours} onClick={changerEtat} className="h-10 md:h-9 flex-auto px-3 md:flex-none">
            Réactiver
          </Button>
        )}
      </div>
      {resultat && (
        <div>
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
