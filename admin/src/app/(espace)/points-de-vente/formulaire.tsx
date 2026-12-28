"use client";

import { useActionState } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { creer } from "./actions";

type Choix = { code: string; nom: string };

function Liste({ nom, libelle, choix, valeur }: { nom: string; libelle: string; choix: Choix[]; valeur?: string }) {
  return (
    <div className="grid gap-2">
      <Label htmlFor={nom}>{libelle}</Label>
      <select
        id={nom}
        name={nom}
        // React vide le formulaire après l'envoi : la clé réapplique le choix rendu par le serveur.
        key={valeur}
        defaultValue={valeur ?? ""}
        required
        className="h-12 w-full rounded-lg border border-input bg-background px-2.5 text-base outline-none focus-visible:border-ring focus-visible:ring-3 focus-visible:ring-ring/50"
      >
        <option value="" disabled>
          Choisir
        </option>
        {choix.map(({ code, nom: texte }) => (
          <option key={code} value={code}>
            {texte}
          </option>
        ))}
      </select>
    </div>
  );
}

function Texte({ nom, libelle, valeur }: { nom: string; libelle: string; valeur?: string }) {
  return (
    <div className="grid gap-2">
      <Label htmlFor={nom}>{libelle}</Label>
      <Input id={nom} name={nom} defaultValue={valeur} maxLength={80} required className="h-12 text-base md:text-base" />
    </div>
  );
}

export function Formulaire({ pays, devises }: { pays: Choix[]; devises: Choix[] }) {
  const [etat, action, enCours] = useActionState(creer, {});
  return (
    <form action={action} className="grid max-w-2xl gap-5 sm:grid-cols-2">
      <Texte nom="nom" libelle="Nom" valeur={etat.saisie?.nom} />
      <Texte nom="ville" libelle="Ville" valeur={etat.saisie?.ville} />
      <Liste nom="pays" libelle="Pays" choix={pays} valeur={etat.saisie?.pays} />
      <Liste nom="devise" libelle="Devise locale" choix={devises} valeur={etat.saisie?.devise} />
      <div className="grid gap-3 sm:col-span-2 sm:justify-items-start">
        {etat.erreur && (
          <p role="alert" className="text-sm font-semibold text-destructive">
            {etat.erreur}
          </p>
        )}
        {etat.cree && (
          <p role="status" className="text-sm font-semibold">
            {etat.cree} est créé.
          </p>
        )}
        <Button type="submit" disabled={enCours} className="h-12 px-6 text-base">
          {enCours ? "Création en cours" : "Créer le point de vente"}
        </Button>
      </div>
    </form>
  );
}
