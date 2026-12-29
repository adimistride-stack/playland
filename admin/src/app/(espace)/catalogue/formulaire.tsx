"use client";

import Link from "next/link";
import { useActionState, useState } from "react";
import { Button, buttonVariants } from "@/components/ui/button";
import { Label } from "@/components/ui/label";
import { SUIVIS, type Modele } from "@/lib/catalogue";
import { cn } from "cn";
import { Liste, Texte, type Choix } from "../champs";
import { Panneau } from "../panneau";
import { enregistrer } from "./actions";
import { ChampPhoto } from "./photo";

const ZONE =
  "field-sizing-content max-h-48 min-h-10 w-full resize-none rounded-lg border border-input bg-card px-2.5 py-2 text-base md:min-h-9 md:py-1.5 md:text-sm outline-none focus-visible:border-ring focus-visible:ring-3 focus-visible:ring-ring/50";

export function Formulaire({
  categories,
  modele,
  codes,
  envoi,
}: {
  categories: Choix[];
  modele?: Modele;
  codes?: string;
  /** L'envoi où revenir une fois le modèle créé. */
  envoi?: string;
}) {
  const [photo, setPhoto] = useState<Blob>();
  const [etat, action, enCours] = useActionState(enregistrer.bind(null, modele?.id ?? null), {});
  const valeurs = etat.saisie ?? (modele && { ...modele, codes: modele.codes.join("\n") });
  return (
    <form
      action={(formulaire) => {
        if (photo) formulaire.set("photo", photo);
        action(formulaire);
      }}
      className="flex flex-col *:last:grow"
    >
      {envoi && <input type="hidden" name="envoi" value={envoi} />}
      <Panneau>
        <div className="grid gap-5 @md:grid-cols-2 @4xl:grid-cols-3 @6xl:grid-cols-4">
          <Texte nom="marque" libelle="Marque" valeur={valeurs?.marque} />
          <Texte
            nom="nom"
            libelle="Nom du modèle"
            valeur={valeurs?.nom}
            maxLength={120}
            placeholder="iPhone 15 128 Go Noir"
          />
          <div className="@md:col-span-2 @4xl:col-span-1">
            <Liste nom="categorie" libelle="Catégorie" choix={categories} valeur={valeurs?.categorie} />
          </div>
          <div className="col-span-full @6xl:col-span-1">
            <ChampPhoto actuelle={modele?.photo ?? null} onPhoto={setPhoto} />
          </div>
          <fieldset className="col-span-full grid gap-3 @md:grid-cols-2 @6xl:col-span-2">
            <legend className="mb-2 text-sm font-medium">Type de suivi</legend>
            {SUIVIS.map(({ code, nom, explication }) => (
              <label
                key={code}
                className="flex cursor-pointer gap-3 rounded-lg border border-input p-3 has-checked:border-foreground has-checked:bg-muted has-focus-visible:ring-3 has-focus-visible:ring-ring/50"
              >
                <input
                  // Même raison que pour les listes : garder le choix après l'envoi.
                  key={valeurs?.suivi}
                  type="radio"
                  name="suivi"
                  value={code}
                  defaultChecked={valeurs?.suivi === code}
                  required
                  className="mt-1 size-4 shrink-0 accent-foreground"
                />
                <span>
                  <span className="font-semibold">{nom}</span>
                  <span className="block text-sm text-muted-foreground">{explication}</span>
                </span>
              </label>
            ))}
          </fieldset>
          <div className="grid content-start gap-2">
            <Label htmlFor="codes">Codes-barres de la boîte (facultatifs)</Label>
            <textarea
              id="codes"
              name="codes"
              rows={1}
              defaultValue={valeurs?.codes ?? codes}
              spellCheck={false}
              autoCapitalize="none"
              aria-describedby="aide-codes"
              className={ZONE}
            />
            <p id="aide-codes" className="text-sm text-muted-foreground">
              Un par ligne. Ils permettent de reconnaître le modèle par scan.
            </p>
          </div>
          <div className="grid content-start gap-2">
            <Label htmlFor="description">Description (facultative)</Label>
            <textarea
              id="description"
              name="description"
              rows={1}
              maxLength={500}
              defaultValue={valeurs?.description}
              className={ZONE}
            />
          </div>
          <div className="col-span-full grid gap-3">
            {etat.erreur && (
              <p role="alert" className="text-sm font-semibold text-destructive">
                {etat.erreur}
              </p>
            )}
            <div className="flex flex-wrap gap-3">
              <Button type="submit" disabled={enCours} className="h-10 md:h-9 flex-auto px-4 @xl:flex-none">
                {enCours ? "Enregistrement en cours" : modele ? "Enregistrer" : "Créer le modèle"}
              </Button>
              <Link href="/catalogue" className={cn(buttonVariants({ variant: "outline" }), "h-10 md:h-9 flex-auto px-4 @xl:flex-none")}>
                Annuler
              </Link>
            </div>
          </div>
        </div>
      </Panneau>
    </form>
  );
}
