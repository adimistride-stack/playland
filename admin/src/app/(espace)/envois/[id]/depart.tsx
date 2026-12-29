"use client";

import { Camera } from "lucide-react";
import { useRef, useState, useTransition } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import type { Unite } from "@/lib/envois";
import { Liste } from "../../champs";
import { Confirmer } from "../../confirmer";
import { Panneau } from "../../panneau";
import { partir, retirer, scanner } from "../actions";
import { Lecteur } from "./lecteur";

const PANNE = "Le serveur ne répond pas. Vérifiez la connexion Internet, puis réessayez.";

type Telephone = { id: string; nom: string; quantite: number };
type Message = { texte: string; erreur: boolean };

function Annonce({ message }: { message?: Message }) {
  return (
    message && (
      <p
        role={message.erreur ? "alert" : "status"}
        className={message.erreur ? "font-semibold text-destructive" : "font-semibold"}
      >
        {message.texte}
      </p>
    )
  );
}

export function Scans({
  envoi,
  telephones,
  unites,
  modifiable,
}: {
  envoi: string;
  telephones: Telephone[];
  unites: Unite[];
  modifiable: boolean;
}) {
  const nomDe = (modele: string) => telephones.find(({ id }) => id === modele)?.nom ?? "";
  return (
    <Panneau titre="Téléphones scannés au départ">
      <ul className="grid grid-cols-[repeat(auto-fill,minmax(min(100%,16rem),1fr))] gap-x-6 gap-y-2">
        {telephones.map(({ id, nom, quantite }) => (
          <li key={id} className="flex justify-between gap-4">
            <span className="min-w-0 break-words">{nom}</span>
            <span className="shrink-0 font-semibold">
              {unites.filter(({ modele }) => modele === id).length} sur {quantite}
            </span>
          </li>
        ))}
      </ul>
      {modifiable && <Scanner envoi={envoi} telephones={telephones} nomDe={nomDe} />}
      {unites.length > 0 && (
        <ul className="mt-4 grid grid-cols-[repeat(auto-fill,minmax(min(100%,16rem),1fr))] gap-3">
          {unites.map(({ code, modele }) => (
            <li key={code} className="flex items-center justify-between gap-3 rounded-lg border p-3">
              <span className="min-w-0">
                <span className="block font-semibold">{code}</span>
                <span className="block text-sm break-words text-muted-foreground">{nomDe(modele)}</span>
              </span>
              {modifiable && <Retirer envoi={envoi} code={code} />}
            </li>
          ))}
        </ul>
      )}
    </Panneau>
  );
}

function Scanner({ envoi, telephones, nomDe }: { envoi: string; telephones: Telephone[]; nomDe: (id: string) => string }) {
  const formulaire = useRef<HTMLFormElement>(null);
  const champ = useRef<HTMLInputElement>(null);
  const [camera, setCamera] = useState(false);
  const [message, setMessage] = useState<Message>();
  const [enCours, demarrer] = useTransition();

  // Une douchette va plus vite que le réseau : chaque scan part, Next les traite dans l'ordre.
  const envoyer = (code: string) => {
    const modele = String(new FormData(formulaire.current ?? undefined).get("modele-libre") ?? "");
    demarrer(async () => {
      const scan = await scanner(envoi, code, modele).catch(() => ({ erreur: PANNE }));
      if (!("erreur" in scan)) navigator.vibrate?.(100);
      setMessage(
        "erreur" in scan
          ? { texte: scan.erreur, erreur: true }
          : { texte: `${scan.code} ${scan.deja ? "est déjà scanné" : "est en transit"} : ${nomDe(scan.modele)}.`, erreur: false },
      );
    });
  };

  return (
    <div className="mt-4 grid gap-4">
      <form
        ref={formulaire}
        onSubmit={(evenement) => {
          evenement.preventDefault();
          if (!champ.current) return;
          envoyer(champ.current.value);
          champ.current.value = "";
          champ.current.focus();
        }}
        className="grid grid-cols-2 items-end gap-3 @4xl:grid-cols-[minmax(0,1fr)_minmax(0,1fr)_auto_auto]"
      >
        <div className="col-span-full grid gap-2 @4xl:col-span-1">
          <Label htmlFor="code">Étiquette du téléphone, à la douchette ou au clavier</Label>
          <Input
            ref={champ}
            id="code"
            autoComplete="off"
            autoCapitalize="characters"
            spellCheck={false}
            maxLength={48}
            required
            className="h-10 md:h-9 text-base md:text-sm"
          />
        </div>
        <div className="col-span-full @4xl:col-span-1">
          <Liste
            nom="modele-libre"
            libelle="Modèle, pour une étiquette préparée à l'avance"
            choix={telephones.map(({ id, nom }) => ({ code: id, nom }))}
            vide="Celui de l'étiquette"
          />
        </div>
        <Button type="submit" className="h-10 md:h-9 px-4 md:justify-self-start">
          Ajouter
        </Button>
        <Button variant="outline" onClick={() => setCamera(!camera)} aria-expanded={camera} className="h-10 md:h-9 px-4">
          <Camera aria-hidden />
          {camera ? "Fermer" : "Caméra"}
        </Button>
      </form>
      {camera && <Lecteur onCode={envoyer} />}
      <Annonce message={enCours ? { texte: "Enregistrement en cours", erreur: false } : message} />
    </div>
  );
}

function Retirer({ envoi, code }: { envoi: string; code: string }) {
  const [erreur, setErreur] = useState<string | null>(null);
  const [enCours, demarrer] = useTransition();
  return (
    <span className="grid shrink-0 justify-items-end gap-1">
      <Button
        variant="outline"
        disabled={enCours}
        aria-label={`Retirer ${code}`}
        onClick={() => demarrer(async () => setErreur(await retirer(envoi, code).catch(() => PANNE)))}
        className="h-10 md:h-9 px-4"
      >
        Retirer
      </Button>
      {erreur && (
        <span role="alert" className="text-sm font-semibold text-destructive">
          {erreur}
        </span>
      )}
    </span>
  );
}

export function Depart({
  envoi,
  reference,
  attendus,
  scannes,
}: {
  envoi: string;
  reference: string;
  attendus: number;
  scannes: number;
}) {
  const [erreur, setErreur] = useState<string | null>(null);
  const [enCours, demarrer] = useTransition();
  const reste = attendus - scannes;
  return (
    <Panneau titre="Départ">
      <p className="mb-4">
        {reste > 0
          ? `${reste} sur ${attendus} téléphones ne sont pas scannés : ils entreront dans le suivi à la réception.`
          : attendus > 0
            ? "Tous les téléphones sont scannés."
            : "Cet envoi ne contient que des accessoires, suivis par quantité."}
      </p>
      <Confirmer
        bouton="Faire partir l'envoi"
        titre={`Faire partir ${reference} ?`}
        explication="Le vendeur verra l'envoi en attente de réception. Les quantités ne changeront plus et les taux de change seront conservés. Les coûts resteront modifiables. Enregistrez d'abord vos dernières modifications."
        desactive={enCours}
        principal
        onConfirmer={() => demarrer(async () => setErreur(await partir(envoi).catch(() => PANNE)))}
      />
      {erreur && (
        <p role="alert" className="mt-3 text-sm font-semibold text-destructive">
          {erreur}
        </p>
      )}
    </Panneau>
  );
}
