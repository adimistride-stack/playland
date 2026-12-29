"use client";

import { Upload } from "lucide-react";
import { cn } from "cn";
import Link from "next/link";
import { useState, useTransition } from "react";
import { readSheet } from "read-excel-file/browser";
import { Button, buttonVariants } from "@/components/ui/button";
import { lireCopie, lireTableau, type Appareil } from "@/lib/ajout";
import type { Choix } from "../../champs";
import { Panneau } from "../../panneau";
import { ajouter, type Ajout } from "../actions";

const GROS = "h-10 px-4 md:h-9";

function Resultat({ erreur, ajoutes }: Ajout) {
  return (
    <p role="status" className={erreur ? "font-semibold text-destructive" : "font-semibold"}>
      {erreur}
      {ajoutes ? (
        <>
          {ajoutes} appareil(s) ajouté(s).{" "}
          <Link href="/stock" className="underline underline-offset-4">
            Voir le stock
          </Link>
        </>
      ) : null}
    </p>
  );
}

export function UnExcel({ points }: { points: Choix[] }) {
  const [point, setPoint] = useState(points.length === 1 ? points[0].code : "");
  const [lu, setLu] = useState<{ appareils: Appareil[]; vendus: number }>();
  const [resultat, setResultat] = useState<Ajout>({});
  const [enCours, lancer] = useTransition();

  function montrer(tableau: { appareils: Appareil[]; vendus: number }) {
    setLu(tableau);
    setResultat(tableau.appareils.length ? {} : { erreur: "Aucune ligne avec un modèle et sa capacité (GB ou Go)." });
  }

  const [fichier, setFichier] = useState("");

  async function ouvrir(fichier?: File) {
    if (!fichier) return;
    try {
      montrer(lireTableau(await readSheet(fichier)));
    } catch (cause) {
      console.error(cause);
      setResultat({ erreur: "Ce fichier ne se lit pas. Enregistrez-le au format .xlsx." });
    }
  }

  return (
    <Panneau titre="Importer un Excel">
      <div className="grid gap-3">
        <label className="grid gap-1.5 text-sm font-medium">
          Boutique
          <select
            value={point}
            onChange={(e) => setPoint(e.target.value)}
            className="h-10 rounded-lg border border-input bg-card px-2.5 text-base md:h-9 md:text-sm"
          >
            <option value="">Choisir</option>
            {points.map(({ code, nom }) => (
              <option key={code} value={code}>
                {nom}
              </option>
            ))}
          </select>
        </label>
        {/* Le bouton du navigateur s'affiche dans la langue du navigateur : le nôtre le remplace. */}
        <div className="grid gap-1.5 text-sm font-medium">
          Fichier .xlsx
          <div className="flex flex-wrap items-center gap-3">
            <input
              id="fichier-excel"
              type="file"
              accept=".xlsx"
              onChange={(e) => {
                setFichier(e.target.files?.[0]?.name ?? "");
                ouvrir(e.target.files?.[0]);
              }}
              className="peer sr-only"
            />
            <label
              htmlFor="fichier-excel"
              className={cn(
                buttonVariants({ variant: "outline" }),
                "h-10 cursor-pointer gap-2 px-4 peer-focus-visible:border-ring peer-focus-visible:ring-3 peer-focus-visible:ring-ring/50 md:h-9",
              )}
            >
              <Upload aria-hidden className="size-4" />
              Choisir un fichier
            </label>
            <span className="min-w-0 font-normal break-all text-muted-foreground">
              {fichier || "Aucun fichier choisi"}
            </span>
          </div>
        </div>
        <label className="grid gap-1.5 text-sm font-medium">
          Ou collez les cellules copiées dans Excel
          <textarea
            rows={4}
            onChange={(e) => montrer(lireCopie(e.target.value))}
            className="rounded-lg border border-input bg-card px-2.5 py-2 text-base md:text-sm"
          />
        </label>
        {lu && lu.appareils.length > 0 && (
          <>
            <p className="text-sm">
              {lu.appareils.length} appareil(s) à ajouter, {lu.vendus} ligne(s) « VENDU » laissée(s) de côté. Les prix
              d&apos;achat ne sont pas lus.
            </p>
            <ul className="max-h-64 divide-y overflow-y-auto border-y text-sm">
              {lu.appareils.map((a, rang) => (
                <li key={rang} className="py-1">
                  <span className="font-semibold">
                    {a.marque} {a.nom}
                  </span>
                  {[a.batterie !== null && `batterie ${a.batterie} %`, a.etat, a.remarque]
                    .filter(Boolean)
                    .map((texte) => `, ${texte}`)}
                </li>
              ))}
            </ul>
            <Button
              type="button"
              disabled={enCours || !point}
              className={`${GROS} justify-self-start`}
              onClick={() =>
                lancer(async () => {
                  const reponse = await ajouter(point, lu.appareils);
                  setResultat(reponse);
                  if (reponse.ajoutes) setLu(undefined);
                })
              }
            >
              Ajouter {lu.appareils.length} appareil(s)
            </Button>
          </>
        )}
        <Resultat {...resultat} />
      </div>
    </Panneau>
  );
}
