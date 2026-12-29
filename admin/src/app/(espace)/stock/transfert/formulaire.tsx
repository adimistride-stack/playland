"use client";

import { ArrowRightLeft } from "lucide-react";
import Link from "next/link";
import { startTransition, useActionState, useState } from "react";
import { Button, buttonVariants } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { cn } from "cn";
import { Liste, type Choix } from "../../champs";
import { Panneau } from "../../panneau";
import { faireTransfert } from "../actions";

type Article = { point: string; modele: string; nom: string; parUnite: boolean; disponible: number; codes: string[] };

export function FormulaireTransfert({
  points,
  articles,
  origine,
  code,
  modele,
}: {
  points: Choix[];
  articles: Article[];
  origine: string;
  code: string;
  modele: string;
}) {
  const [erreur, transferer, enCours] = useActionState(faireTransfert, null);
  const [depart, setDepart] = useState(origine);
  const presents = articles
    .filter((a) => a.point === depart)
    // Ce qu'on est venu transférer d'abord.
    .toSorted((a, b) => Number(b.modele === modele || b.codes.includes(code)) - Number(a.modele === modele || a.codes.includes(code)));
  return (
    <form
      onSubmit={(evenement) => {
        evenement.preventDefault();
        const saisie = new FormData(evenement.currentTarget);
        startTransition(() => transferer(saisie));
      }}
      className="mt-4 grid gap-4"
    >
      <Panneau>
        <div className="grid gap-4 sm:grid-cols-2">
          <div className="grid" onChange={(e) => setDepart((e.target as unknown as HTMLSelectElement).value)}>
            <Liste nom="origine" libelle="De la boutique" choix={points} valeur={origine || undefined} />
          </div>
          <Liste nom="destination" libelle="Vers la boutique" choix={points.filter((p) => p.code !== depart)} />
        </div>
      </Panneau>
      <Panneau titre="Articles à transférer">
        {presents.length === 0 ? (
          <p className="text-muted-foreground">
            {depart ? "Cette boutique n'a rien en stock." : "Choisissez la boutique de départ."}
          </p>
        ) : (
          <ul key={depart} className="divide-y">
            {presents.map((article) => (
              <li key={article.modele} className="py-3">
                {article.parUnite ? (
                  <details open={article.modele === modele || article.codes.includes(code)}>
                    <summary className="cursor-pointer font-semibold">
                      {article.nom} <span className="text-muted-foreground">({article.disponible} en stock)</span>
                    </summary>
                    <ul className="mt-2 grid grid-cols-[repeat(auto-fill,minmax(10rem,1fr))] gap-1">
                      {article.codes.map((unite) => (
                        <li key={unite}>
                          <label className="flex min-h-9 cursor-pointer items-center gap-2 text-sm">
                            <input
                              type="checkbox"
                              name="code"
                              value={unite}
                              defaultChecked={unite === code}
                              className="size-4 accent-primary"
                            />
                            {unite}
                          </label>
                        </li>
                      ))}
                    </ul>
                  </details>
                ) : (
                  <label className="flex flex-wrap items-center justify-between gap-3">
                    <span className="font-semibold">
                      {article.nom} <span className="text-muted-foreground">({article.disponible} en stock)</span>
                    </span>
                    <input type="hidden" name="accessoire" value={article.modele} />
                    <Input
                      type="number"
                      name={`quantite-${article.modele}`}
                      min={0}
                      max={article.disponible}
                      placeholder="0"
                      className="h-9 w-24 text-base md:text-sm"
                    />
                  </label>
                )}
              </li>
            ))}
          </ul>
        )}
      </Panneau>
      <p className="text-sm text-muted-foreground">
        La marchandise est en transit jusqu&apos;à ce que la boutique d&apos;arrivée la scanne, comme un envoi.
      </p>
      {erreur && (
        <p role="alert" className="text-sm font-semibold text-destructive">
          {erreur}
        </p>
      )}
      <div className="flex flex-wrap justify-end gap-2">
        <Link href="/stock" className={cn(buttonVariants({ variant: "outline" }), "h-9 px-4")}>
          Annuler
        </Link>
        <Button type="submit" disabled={enCours} className="h-9 px-4">
          <ArrowRightLeft aria-hidden />
          {enCours ? "Transfert en cours" : "Transférer"}
        </Button>
      </div>
    </form>
  );
}
