"use client";

import { Plus, X } from "lucide-react";
import { startTransition, useActionState, useState } from "react";
import { Button } from "@/components/ui/button";
import { FRAIS, type Saisie } from "@/lib/envois";
import { Liste, Texte, type Choix } from "../champs";
import { Panneau } from "../panneau";
import { corriger, enregistrer, type EtatEnvoi } from "./actions";

type Props = {
  /** Absent pour un nouvel envoi. */
  id?: string;
  saisie: Saisie;
  modeles: Choix[];
  devises: Choix[];
};

export function FormulaireEnvoi({ id, saisie, modeles, devises, points }: Props & { points: Choix[] }) {
  const [etat, action, enCours] = useActionState(enregistrer.bind(null, id ?? null), {});
  const [lignes, setLignes] = useState(() => saisie.lignes.map((ligne, cle) => ({ ...ligne, cle })));
  const [suivante, setSuivante] = useState(saisie.lignes.length);
  const ajouter = () => {
    setLignes([...lignes, { modele: "", quantite: "", prix: "", devise: saisie.lignes[0].devise, cle: suivante }]);
    setSuivante(suivante + 1);
  };
  return (
    <Formulaire action={action}>
      <div className="flex min-w-0 flex-col gap-4 *:last:grow">
        <Panneau titre="Destination">
          <div className="grid gap-4 @xl:grid-cols-3">
            <Liste nom="point" libelle="Point de vente" choix={points} valeur={saisie.point || undefined} />
            <Texte nom="date" libelle="Date d'envoi" type="date" valeur={saisie.date} />
            <Texte
              nom="reference"
              libelle="Référence (facultative)"
              valeur={saisie.reference}
              required={false}
              maxLength={40}
              autoComplete="off"
              placeholder="Attribuée si elle est vide"
            />
          </div>
        </Panneau>
        <Panneau titre="Marchandise">
          <ul className="grid gap-4 divide-y @4xl:gap-3 @4xl:divide-y-0">
            {lignes.map(({ cle, ...ligne }, rang) => (
              <li
                key={cle}
                className="grid grid-cols-2 items-end gap-3 pb-4 last:pb-0 @4xl:grid-cols-[minmax(0,3fr)_minmax(0,1fr)_minmax(0,1.5fr)_minmax(0,1.5fr)_auto] @4xl:pb-0"
              >
                <div className="col-span-full @4xl:col-span-1">
                  <Liste
                    nom="modele"
                    id={`modele-${cle}`}
                    libelle={`Modèle ${rang + 1}`}
                    choix={modeles}
                    valeur={ligne.modele || undefined}
                  />
                </div>
                <Texte
                  nom="quantite"
                  id={`quantite-${cle}`}
                  libelle="Quantité"
                  valeur={ligne.quantite}
                  inputMode="numeric"
                  autoComplete="off"
                  maxLength={4}
                />
                <PrixAchat cle={cle} prix={ligne.prix} />
                <div className={lignes.length > 1 ? undefined : "col-span-full @4xl:col-span-2"}>
                  <Liste nom="devise" id={`devise-${cle}`} libelle="Devise" choix={devises} valeur={ligne.devise} />
                </div>
                {lignes.length > 1 && (
                  <Button
                    variant="outline"
                    onClick={() => setLignes(lignes.filter((autre) => autre.cle !== cle))}
                    aria-label={`Retirer la ligne ${rang + 1}`}
                    className="h-10 md:h-9 @4xl:w-9"
                  >
                    <X aria-hidden />
                    <span className="@4xl:hidden">Retirer</span>
                  </Button>
                )}
              </li>
            ))}
          </ul>
          <Button variant="outline" onClick={ajouter} className="mt-4 h-10 md:h-9 px-4">
            <Plus aria-hidden />
            Ajouter un modèle
          </Button>
        </Panneau>
      </div>
      <div className="flex min-w-0 flex-col gap-4 *:first:grow">
        <Frais saisie={saisie} devises={devises} />
        <Envoyer etat={etat} fait="L'envoi est enregistré." enCours={enCours} libelle={id ? "Enregistrer" : "Créer l'envoi"} />
      </div>
    </Formulaire>
  );
}

/** Après le départ : les quantités ne bougent plus, les coûts se corrigent encore. */
export function FormulaireCouts({ id, saisie, modeles, devises }: Props & { id: string }) {
  const [etat, action, enCours] = useActionState(corriger.bind(null, id), {});
  return (
    <Formulaire action={action} empile>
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
function Formulaire({
  action,
  empile,
  children,
}: {
  action: (formulaire: FormData) => void;
  /** Blocs l'un sous l'autre : côte à côte, un prix d'achat seul laisserait un vide sous lui. */
  empile?: boolean;
  children: React.ReactNode;
}) {
  return (
    <div className="@container">
      <form
        onSubmit={(evenement) => {
          evenement.preventDefault();
          const formulaire = new FormData(evenement.currentTarget);
          startTransition(() => action(formulaire));
        }}
        className={empile ? "grid gap-4" : "grid gap-4 @6xl:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]"}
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
