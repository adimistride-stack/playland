"use client";

import { Check, Info } from "lucide-react";
import Link from "next/link";
import { useActionState, useState } from "react";
import { cn } from "cn";
import { Button } from "@/components/ui/button";
import { Liste, Texte, type Choix } from "../champs";
import { BOUTON_PAGE, CADRE, TEINTES } from "../panneau";
import { enregistrer } from "./actions";

type Props = {
  devises: Choix[];
  reference: string;
  /** Le taux en vigueur de chaque devise, déjà écrit. */
  taux: Record<string, string>;
  locale: string;
  aujourdhui: string;
  delai: number;
  destinataire: string;
  destinataires: Choix[];
  children: React.ReactNode;
};

export function Formulaire({ devises, reference, taux, aujourdhui, delai, destinataire, destinataires, children, ...props }: Props) {
  const [etat, action, enCours] = useActionState(enregistrer, {});
  const [locale, setLocale] = useState(props.locale);
  const delais = [...new Set([5, 10, 15, 30, 60, delai])].sort((a, b) => a - b);
  return (
    <form action={action}>
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="mr-auto text-2xl font-bold">Paramètres</h1>
        <Button type="submit" name="bloc" value="tout" disabled={enCours} className={BOUTON_PAGE}>
          <Check aria-hidden />
          Enregistrer
        </Button>
      </div>
      {etat.erreur && (
        <p role="alert" className="mt-2 text-sm font-semibold text-destructive">
          {etat.erreur}
        </p>
      )}
      {etat.fait && (
        <p role="status" className="mt-2 text-sm font-semibold text-accent-foreground">
          Les réglages sont enregistrés.
        </p>
      )}
      <div className="mt-4 grid items-start gap-4 xl:grid-cols-2">
        <div className="grid min-w-0 gap-4">
          <section className={cn(CADRE, "p-5")}>
            <h2 className="mb-4 text-base font-bold">Devises et conversions</h2>
            <div className="grid gap-4 sm:grid-cols-2">
              <Liste nom="reference" libelle="Devise de référence" choix={devises} valeur={reference} />
              <div className="grid min-w-0 gap-1.5">
                <label htmlFor="locale" className="text-sm font-medium">
                  Devise locale
                </label>
                <select
                  id="locale"
                  name="locale"
                  value={locale}
                  onChange={(e) => setLocale(e.target.value)}
                  className="h-10 w-full rounded-lg border border-input bg-card px-2.5 text-base outline-none focus-visible:ring-3 focus-visible:ring-ring/50 md:h-9 md:text-sm"
                >
                  {devises
                    .filter(({ code }) => code !== "EUR")
                    .map(({ code, nom }) => (
                      <option key={code} value={code}>
                        {nom}
                      </option>
                    ))}
                </select>
              </div>
              <Texte
                key={`${locale}-${taux[locale]}`}
                nom="taux"
                libelle="Taux pour 1 euro"
                valeur={taux[locale]}
                inputMode="decimal"
                autoComplete="off"
                maxLength={20}
                required={false}
              />
              <Texte nom="effet" libelle="Date d'effet" type="date" valeur={aujourdhui} min={aujourdhui} required={false} />
            </div>
            <p className={cn("mt-4 flex gap-2 rounded-lg p-3 text-sm", TEINTES.bleu)}>
              <Info aria-hidden className="mt-0.5 size-4 shrink-0" />
              Le taux enregistré sur un arrivage ou une vente reste inchangé lors des mises à jour.
            </p>
            <div className="mt-4 flex flex-wrap items-center justify-end gap-4">
              <Link href="?historique=1" scroll={false} className="text-sm font-semibold text-accent-foreground">
                Historique des taux
              </Link>
              <Button type="submit" name="bloc" value="devises" disabled={enCours} className={BOUTON_PAGE}>
                <Check aria-hidden />
                Mettre à jour
              </Button>
            </div>
          </section>
          <section className={cn(CADRE, "p-5")}>
            <h2 className="mb-4 text-base font-bold">Règles de vente</h2>
            <div className="grid gap-4">
              <Liste
                nom="delai"
                libelle="Délai d'annulation avec motif"
                choix={delais.map((m) => ({ code: String(m), nom: `${m} minute${m > 1 ? "s" : ""}` }))}
                valeur={String(delai)}
              />
              <Liste
                nom="destinataire"
                libelle="Compte destinataire des paiements mobiles"
                choix={destinataires}
                valeur={destinataire}
              />
              <p className="text-sm text-muted-foreground">
                Un paiement envoyé directement au responsable est exclu du solde du vendeur.
              </p>
            </div>
          </section>
        </div>
        <div className="grid min-w-0 gap-4">{children}</div>
      </div>
    </form>
  );
}
