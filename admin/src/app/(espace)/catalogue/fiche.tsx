"use client";

import { Barcode, Check, Pencil } from "lucide-react";
import Link from "next/link";
import { startTransition, useActionState, useRef, useState } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { SUIVIS, type Modele } from "@/lib/catalogue";
import { Lecteur } from "../envois/[id]/lecteur";
import { Liste, Texte, type Choix } from "../champs";
import { enregistrerFiche } from "./actions";
import { Vignette } from "./vignette";

export type Sous = Choix & { parent: string };

export function Fiche({
  modele,
  principale,
  sous,
  principales,
  sousCategories,
  devises,
  prix,
  devise,
  historique,
  conversions,
}: {
  modele: Modele;
  principale: string;
  sous: string;
  principales: Choix[];
  sousCategories: Sous[];
  devises: Choix[];
  prix: string;
  devise: string;
  historique: { id: string; date: string; montant: string; auteur: string }[];
  conversions: string[];
}) {
  const [etat, enregistrer, enCours] = useActionState(enregistrerFiche.bind(null, modele.id), {});
  const [categorie, setCategorie] = useState(principale);
  const [camera, setCamera] = useState(false);
  const codes = useRef<HTMLInputElement>(null);
  const passes = (lignes: typeof historique) =>
    lignes.map(({ id, date, montant, auteur }) => (
      <li key={id} title={auteur} className="flex justify-between gap-3 border-b py-3 last:border-b-0">
        <span className="text-muted-foreground">{date}</span>
        <span className="font-semibold">{montant}</span>
      </li>
    ));
  return (
    <section id="fiche" className="min-w-0 rounded-xl border bg-card p-4 shadow-xs sm:p-5">
      <div className="flex items-center justify-between gap-3">
        <h2 className="text-base font-bold">Fiche du modèle</h2>
        <Link
          href={`/catalogue/${modele.id}/modifier`}
          aria-label="Modifier le nom, la marque et la photo"
          title="Modifier le nom, la marque et la photo"
          className="flex size-9 items-center justify-center rounded-lg outline-none hover:bg-muted focus-visible:ring-3 focus-visible:ring-ring/50"
        >
          <Pencil aria-hidden className="size-4" />
        </Link>
      </div>
      <div className="mt-3 flex items-center gap-3">
        <Vignette photo={modele.photo} className="size-16" />
        <div className="min-w-0">
          <p className="font-semibold break-words">{modele.nom}</p>
          <p className="text-sm break-words text-muted-foreground">
            {[modele.marque, modele.description].filter(Boolean).join(" · ")}
          </p>
        </div>
      </div>
      {/* Envoi par onSubmit : React viderait les champs après un refus. */}
      <form
        onSubmit={(evenement) => {
          evenement.preventDefault();
          const formulaire = new FormData(evenement.currentTarget);
          startTransition(() => enregistrer(formulaire));
        }}
        className="mt-4 grid grid-cols-2 gap-x-3 gap-y-4"
      >
        <div className="grid min-w-0 gap-1.5" onChange={(e) => setCategorie((e.target as unknown as HTMLSelectElement).value)}>
          <Liste nom="categorie" libelle="Catégorie" choix={principales} valeur={principale} />
        </div>
        <Liste
          // Les sous-catégories suivent la catégorie choisie.
          key={categorie}
          nom="sous"
          libelle="Sous-catégorie"
          vide="Aucune"
          choix={sousCategories.filter(({ parent }) => parent === categorie)}
          valeur={categorie === principale ? sous : ""}
        />
        <Liste nom="suivi" libelle="Suivi" choix={SUIVIS} valeur={modele.suivi} />
        <Texte
          nom="seuil"
          libelle="Seuil d'alerte"
          valeur={modele.seuil_alerte === null ? "" : `${modele.seuil_alerte} unité${modele.seuil_alerte > 1 ? "s" : ""}`}
          placeholder="Aucun"
          autoComplete="off"
          required={false}
          maxLength={14}
        />
        <div className="col-span-full grid gap-1.5">
          <Label htmlFor="codes">Code-barres de la boîte</Label>
          <div className="relative">
            <Input
              ref={codes}
              id="codes"
              name="codes"
              defaultValue={modele.codes.join(", ")}
              autoComplete="off"
              spellCheck={false}
              className="h-10 pr-11 text-base md:h-9 md:text-sm"
            />
            <button
              type="button"
              onClick={() => setCamera(!camera)}
              aria-expanded={camera}
              aria-label="Scanner le code-barres avec la caméra"
              className="absolute top-0 right-0 flex h-full w-10 items-center justify-center rounded-lg text-muted-foreground outline-none focus-visible:ring-3 focus-visible:ring-ring/50"
            >
              <Barcode aria-hidden className="size-4" />
            </button>
          </div>
          {camera && (
            <Lecteur
              attendu={/^[A-Za-z0-9._/+-]{4,48}$/}
              formats={["EAN13", "EAN8", "UPCA", "Code128"]}
              consigne="Placez le code-barres de la boîte devant la caméra."
              onCode={(code) => {
                if (codes.current) codes.current.value = code;
                setCamera(false);
              }}
            />
          )}
        </div>
        <Texte
          nom="montant"
          libelle="Prix de vente"
          valeur={prix}
          inputMode="decimal"
          autoComplete="off"
          required={false}
          maxLength={20}
        />
        <Liste nom="devise" libelle="Devise" choix={devises} valeur={devise} />
        <div className="col-span-full text-sm">
          <h3 className="font-bold">Historique des prix</h3>
          {historique.length === 0 ? (
            <p className="py-3 text-muted-foreground">Aucun prix pour l&apos;instant.</p>
          ) : (
            <ul>{passes(historique.slice(0, 2))}</ul>
          )}
          {(historique.length > 2 || conversions.length > 0) && (
            <details>
              <summary className="cursor-pointer py-1 text-muted-foreground">Voir plus</summary>
              {conversions.length > 0 && <p className="py-2">Au taux du jour : {conversions.join(", ")}</p>}
              <ul>{passes(historique.slice(2))}</ul>
            </details>
          )}
        </div>
        {etat.erreur && (
          <p role="alert" className="col-span-full text-sm font-semibold text-destructive">
            {etat.erreur}
          </p>
        )}
        {etat.fait && !enCours && (
          <p role="status" className="col-span-full text-sm font-semibold">
            Les modifications sont enregistrées.
          </p>
        )}
        <Button type="submit" disabled={enCours} className="col-span-full h-10 md:h-9">
          <Check aria-hidden />
          {enCours ? "Enregistrement en cours" : "Enregistrer les modifications"}
        </Button>
      </form>
    </section>
  );
}
