"use client";

import { startTransition, useActionState } from "react";
import { Button } from "@/components/ui/button";
import { FRAIS, type Saisie } from "@/lib/envois";
import { Liste, Texte, type Choix } from "../champs";
import { Panneau } from "../panneau";
import { corriger, type EtatEnvoi } from "./actions";

type Props = {
  /** Absent pour un nouvel envoi. */
  id?: string;
  saisie: Saisie;
  modeles: Choix[];
  devises: Choix[];
};

/** Après le départ : les quantités ne bougent plus, les coûts se corrigent encore. */
export function FormulaireCouts({ id, saisie, modeles, devises }: Props & { id: string }) {
  const [etat, action, enCours] = useActionState(corriger.bind(null, id), {});
  return (
    <Formulaire action={action}>
      <Panneau titre="Prix d'achat">
        <ul className="grid gap-4">
          {saisie.lignes.map(({ modele, quantite, prix, devise }) => (
            <li key={modele} className="grid grid-cols-2 items-end gap-3 @4xl:grid-cols-[minmax(0,2fr)_minmax(0,1fr)_minmax(0,1fr)]">
              <p className="col-span-full break-words @4xl:col-span-1 @4xl:self-center">
                <input type="hidden" name="modele" value={modele} />
                <span className="font-semibold">{modeles.find(({ code }) => code === modele)?.nom}</span>, {quantite}
              </p>
              <PrixAchat cle={modele} prix={prix} />
              <Liste nom="devise" id={`devise-${modele}`} libelle="Devise" choix={devises} valeur={devise} />
            </li>
          ))}
        </ul>
      </Panneau>
      <Frais saisie={saisie} devises={devises} />
      <Envoyer etat={etat} fait="Les coûts sont enregistrés." enCours={enCours} libelle="Corriger les coûts" />
    </Formulaire>
  );
}

// Envoi par onSubmit : avec l'attribut action, React viderait les champs après chaque refus.
function Formulaire({ action, children }: { action: (formulaire: FormData) => void; children: React.ReactNode }) {
  return (
    <div className="@container">
      <form
        onSubmit={(evenement) => {
          evenement.preventDefault();
          const formulaire = new FormData(evenement.currentTarget);
          startTransition(() => action(formulaire));
        }}
        className="grid gap-4"
      >
        {children}
      </form>
    </div>
  );
}

function PrixAchat({ cle, prix }: { cle: string | number; prix: string }) {
  return (
    <Texte
      nom="prix"
      id={`prix-${cle}`}
      libelle="Prix d'achat unitaire"
      valeur={prix}
      inputMode="decimal"
      autoComplete="off"
      maxLength={20}
    />
  );
}

function Frais({ saisie, devises }: { saisie: Saisie; devises: Choix[] }) {
  return (
    <Panneau titre="Frais d'approche (facultatifs)">
      <div className="grid gap-4 @4xl:grid-cols-3">
        {FRAIS.map(({ nature, nom }, rang) => (
          <div key={nature} className="grid grid-cols-2 gap-3">
            <Texte
              nom={nature}
              libelle={nom}
              valeur={saisie.frais[rang].montant}
              required={false}
              inputMode="decimal"
              autoComplete="off"
              maxLength={20}
            />
            <Liste nom={`devise-${nature}`} libelle="Devise" choix={devises} valeur={saisie.frais[rang].devise} />
          </div>
        ))}
      </div>
      <p className="mt-3 text-sm text-muted-foreground">
        Répartis entre les modèles selon leur valeur d&apos;achat. Un vendeur ne voit ni ces frais, ni les prix d&apos;achat.
      </p>
    </Panneau>
  );
}

function Envoyer({ etat, fait, enCours, libelle }: { etat: EtatEnvoi; fait: string; enCours: boolean; libelle: string }) {
  return (
    <div className="grid gap-3">
      {etat.erreur && (
        <p role="alert" className="text-sm font-semibold text-destructive">
          {etat.erreur}
        </p>
      )}
      {etat.fait && !enCours && (
        <p role="status" className="text-sm font-semibold">
          {fait}
        </p>
      )}
      <Button type="submit" disabled={enCours} className="h-10 md:h-9 justify-self-start px-4">
        {enCours ? "Enregistrement en cours" : libelle}
      </Button>
    </div>
  );
}
