"use client";

import Image from "next/image";
import Link from "next/link";
import { useState, useTransition } from "react";
import { Button, buttonVariants } from "@/components/ui/button";
import type { Signalement } from "@/lib/envois";
import { cn } from "cn";
import { Liste, Texte, type Choix } from "../../champs";
import { Confirmer } from "../../confirmer";
import { Panneau } from "../../panneau";
import { classer, declarer, reconnaitre, rouvrir } from "../actions";

const PANNE = "Le serveur ne répond pas. Vérifiez la connexion Internet, puis réessayez.";

/** Lance une action et garde son message d'erreur. */
function useDecision() {
  const [erreur, setErreur] = useState<string | null>(null);
  const [enCours, demarrer] = useTransition();
  const decider = (action: () => Promise<string | null>) =>
    demarrer(async () => setErreur(await action().catch(() => PANNE)));
  return { erreur, enCours, decider };
}

function Erreur({ texte }: { texte: string | null }) {
  return (
    texte && (
      <p role="alert" className="col-span-full text-sm font-semibold text-destructive">
        {texte}
      </p>
    )
  );
}

export function Manquants({
  envoi,
  telephones,
}: {
  envoi: string;
  telephones: { code: string; nom: string; perdu: boolean }[];
}) {
  const { erreur, enCours, decider } = useDecision();
  if (telephones.length === 0) return null;
  return (
    <>
      <h3 className="mt-6 font-semibold">Téléphones manquants</h3>
      <ul className="mt-2 grid grid-cols-[repeat(auto-fill,minmax(min(100%,16rem),1fr))] gap-3">
        {telephones.map(({ code, nom, perdu }) => (
          <li key={code} className="flex items-center justify-between gap-3 rounded-lg border p-3">
            <span className="min-w-0">
              <span className="block font-semibold">{code}</span>
              <span className="block text-sm break-words text-muted-foreground">
                {nom}, {perdu ? "perdu ou volé" : "en transit"}
              </span>
            </span>
            <Button
              variant="outline"
              disabled={enCours}
              aria-label={perdu ? `Annuler la perte de ${code}` : `Déclarer ${code} perdu`}
              onClick={() => decider(() => declarer(envoi, code, !perdu))}
              className="h-10 md:h-9 px-4"
            >
              {perdu ? "Annuler la perte" : "Déclarer perdu"}
            </Button>
          </li>
        ))}
      </ul>
      <Erreur texte={erreur} />
    </>
  );
}

export function Rouvrir({ envoi, reference }: { envoi: string; reference: string }) {
  const { erreur, enCours, decider } = useDecision();
  return (
    <div className="mt-6 flex flex-wrap items-center gap-3 border-t pt-4">
      <p className="min-w-0 flex-[999_1_20rem]">
        Un produit est arrivé en retard ? Rouvrez la réception : le vendeur pourra le scanner, puis clôturer à nouveau.
      </p>
      <Confirmer
        bouton="Rouvrir la réception"
        titre={`Rouvrir la réception de ${reference} ?`}
        explication="L'envoi reviendra dans l'application du vendeur. Le rapport de la première clôture reste dans l'historique."
        desactive={enCours}
        onConfirmer={() => decider(() => rouvrir(envoi))}
      />
      <Erreur texte={erreur} />
    </div>
  );
}

type Signale = Omit<Signalement, "cree_le"> & { date: string };
type Modele = Choix & { codes: string[]; present: boolean };
type Choisir = { envoi: string; modeles: Modele[]; devises: Choix[]; reference: string };

export function Signalements({ signalements, ...choisir }: { signalements: Signale[] } & Choisir) {
  return (
    <Panneau titre="Produits signalés">
      <ul className="grid gap-4">
        {signalements.map((signale) => (
          <li key={signale.id} className="grid gap-4 rounded-lg border p-4 @2xl:grid-cols-[12rem_minmax(0,1fr)]">
            <a
              href={`/photos/signalements/${signale.id}`}
              target="_blank"
              className="block rounded-lg outline-none focus-visible:ring-3 focus-visible:ring-ring/50"
            >
              <Image
                src={`/photos/signalements/${signale.id}`}
                alt={`Photo du produit ${signale.code}`}
                width={384}
                height={384}
                unoptimized
                className="h-48 w-full rounded-lg border bg-white object-contain"
              />
            </a>
            <div className="grid content-start gap-3">
              <div>
                <p className="font-semibold break-all">{signale.code}</p>
                <p className="text-sm text-muted-foreground">
                  {signale.auteur.nom}, {signale.date}
                </p>
                {signale.commentaire && <p className="mt-1 break-words">{signale.commentaire}</p>}
              </div>
              {signale.traite_le ? (
                <p className="font-semibold">
                  {signale.modele ? `Reconnu : ${signale.modele.marque} ${signale.modele.nom}` : "Classé sans suite"}
                </p>
              ) : (
                <Traiter signale={signale} {...choisir} />
              )}
            </div>
          </li>
        ))}
      </ul>
    </Panneau>
  );
}

function Traiter({ signale, envoi, modeles, devises, reference }: { signale: Signale } & Choisir) {
  const { erreur, enCours, decider } = useDecision();
  const devine = modeles.find(({ codes }) => codes.includes(signale.code))?.code;
  const [choisi, setChoisi] = useState(devine);
  const absent = choisi && !modeles.find(({ code }) => code === choisi)?.present;
  return (
    <form
      onSubmit={(evenement) => {
        evenement.preventDefault();
        const formulaire = new FormData(evenement.currentTarget);
        decider(() => reconnaitre(signale.id, formulaire));
      }}
      onChange={(evenement) => setChoisi(String(new FormData(evenement.currentTarget).get("modele") ?? ""))}
      className="grid gap-3 @xl:grid-cols-3"
    >
      <div className="col-span-full">
        <Liste
          nom="modele"
          id={`modele-${signale.id}`}
          libelle="C'est ce modèle du catalogue"
          choix={modeles}
          valeur={devine}
        />
      </div>
      {absent && (
        <>
          <p className="col-span-full">Il ne figure pas dans l&apos;envoi. Ajoutez-le avec ce qui est vraiment parti.</p>
          <Texte
            nom="quantite"
            id={`quantite-${signale.id}`}
            libelle="Quantité envoyée"
            inputMode="numeric"
            maxLength={4}
          />
          <Texte nom="prix" id={`prix-${signale.id}`} libelle="Prix d'achat unitaire" inputMode="decimal" maxLength={20} />
          <Liste nom="devise" id={`devise-${signale.id}`} libelle="Devise" choix={devises} valeur={reference} />
        </>
      )}
      <Erreur texte={erreur} />
      <div className="col-span-full flex flex-wrap gap-3">
        <Button type="submit" disabled={enCours} className="h-10 md:h-9 flex-auto px-4 md:flex-none">
          {absent ? "Ajouter à l'envoi" : "Rattacher le code"}
        </Button>
        <Link
          href={`/catalogue/nouveau?${new URLSearchParams({ code: signale.code, envoi })}`}
          className={cn(buttonVariants({ variant: "outline" }), "h-10 md:h-9 flex-auto px-4 md:flex-none")}
        >
          Créer le modèle
        </Link>
        <Confirmer
          bouton="Classer sans suite"
          titre={`Classer ${signale.code} ?`}
          explication="Le vendeur verra que ce produit n'est pas ajouté à l'envoi."
          desactive={enCours}
          onConfirmer={() => decider(() => classer(signale.id))}
        />
      </div>
    </form>
  );
}
