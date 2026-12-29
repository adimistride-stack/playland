"use client";

import { Check, Info, KeyRound, Pencil } from "lucide-react";
import { useActionState, useRef, useState, useTransition } from "react";
import { cn } from "cn";
import { Button } from "@/components/ui/button";
import { ecrireTelephone, type Resultat, type Vendeur } from "@/lib/vendeurs";
import { Liste, Texte, type Choix } from "../champs";
import { Confirmer } from "../confirmer";
import { TEINTES } from "../panneau";
import { activer, modifier, reinitialiser } from "./actions";
import { Initiales } from "./initiales";
import { MotDePasse } from "./mot-de-passe";

const PANNE = "Le serveur ne répond pas. Vérifiez la connexion Internet, puis réessayez.";

export function Profil({ vendeur, points }: { vendeur: Vendeur; points: Choix[] }) {
  const { id, nom, actif } = vendeur;
  const [etat, action, enregistre] = useActionState(modifier.bind(null, id), {});
  const [resultat, setResultat] = useState<Resultat>();
  const [enCours, demarrer] = useTransition();
  const formulaire = useRef<HTMLFormElement>(null);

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
  const erreur = etat.erreur ?? (resultat && "erreur" in resultat ? resultat.erreur : undefined);

  return (
    <>
      <div className="flex items-center justify-between gap-3">
        <h2 className="text-base font-bold">Profil du vendeur</h2>
        <button
          type="button"
          aria-label="Modifier le profil"
          onClick={() => formulaire.current?.querySelector("input")?.focus()}
          className="flex size-9 cursor-pointer items-center justify-center rounded-lg hover:bg-muted"
        >
          <Pencil aria-hidden className="size-4" />
        </button>
      </div>
      <div className="mt-2 flex items-center gap-3 text-sm">
        <Initiales nom={nom} />
        <span className="grid min-w-0">
          <span className="truncate font-semibold">{nom}</span>
          <span className="text-muted-foreground">
            {!actif ? "Compte désactivé" : vendeur.mot_de_passe_provisoire ? "Mot de passe provisoire" : "Compte actif"}
          </span>
        </span>
      </div>
      <form ref={formulaire} action={action} className="mt-4 grid gap-4">
        <Texte nom="nom" libelle="Nom complet" valeur={nom} />
        <div className="grid gap-4 sm:grid-cols-2">
          <Texte
            nom="telephone"
            libelle="Téléphone"
            type="tel"
            valeur={vendeur.telephone ? ecrireTelephone(vendeur.telephone) : ""}
            placeholder="Non renseigné"
            required={false}
            maxLength={20}
          />
          <Texte nom="email" libelle="E-mail" type="email" valeur={vendeur.email ?? ""} maxLength={254} />
        </div>
        <Liste nom="point-de-vente" libelle="Point de vente" choix={points} valeur={vendeur.point ?? undefined} />
        {actif && (
          <Confirmer
            bouton="Réinitialiser le mot de passe"
            icone={<KeyRound aria-hidden />}
            titre={`Réinitialiser le mot de passe de ${nom} ?`}
            explication="Son mot de passe actuel ne marchera plus et son téléphone sera déconnecté. Vous recevrez un mot de passe provisoire à lui transmettre."
            desactive={enCours}
            className="w-full gap-2 font-semibold md:flex-auto"
            onConfirmer={() => lancer(() => reinitialiser(id))}
          />
        )}
        {resultat && "motDePasse" in resultat && <MotDePasse nom={nom} valeur={resultat.motDePasse} />}
        <p className={cn("flex gap-2 rounded-lg p-3 text-sm", TEINTES.bleu)}>
          <Info aria-hidden className="mt-0.5 size-4 shrink-0" />
          La désactivation bloque la connexion et conserve toutes les opérations passées.
        </p>
        {erreur && (
          <p role="alert" className="text-sm font-semibold text-destructive">
            {erreur}
          </p>
        )}
        {etat.fait && (
          <p role="status" className="text-sm font-semibold text-accent-foreground">
            Le profil est enregistré.
          </p>
        )}
        <div className="grid grid-cols-2 gap-3">
          {actif ? (
            <Confirmer
              bouton="Désactiver"
              titre={`Désactiver ${nom} ?`}
              explication="Ce vendeur perd l'accès tout de suite. Son historique est conservé et vous pourrez le réactiver."
              desactive={enCours}
              className="w-full font-semibold text-destructive md:flex-auto"
              onConfirmer={changerEtat}
            />
          ) : (
            <Button type="button" variant="outline" disabled={enCours} onClick={changerEtat} className="h-10 font-semibold md:h-9">
              Réactiver
            </Button>
          )}
          <Button type="submit" disabled={enregistre} className="h-10 gap-2 font-semibold md:h-9">
            <Check aria-hidden />
            Enregistrer
          </Button>
        </div>
      </form>
    </>
  );
}
