"use client";

import { cn } from "cn";
import { Check, CircleCheck, PackageCheck, ReceiptText } from "lucide-react";
import Link from "next/link";
import { useActionState, useState } from "react";
import { Button, buttonVariants } from "@/components/ui/button";
import { Erreur, Note } from "../inventaires/chiffres";
import { BOUTON_PAGE, CADRE, TEINTES } from "../panneau";
import { repondre } from "./actions";

const CHOIX = [
  { code: "stock", nom: "Remettre en stock", effet: "Le produit redevient disponible.", Icone: PackageCheck, teinte: "vert" },
  {
    code: "defectueux",
    nom: "Classer comme défectueux",
    effet: "Le produit est compté comme une perte.",
    Icone: CircleCheck,
    teinte: "rouge",
  },
] as const;

/** La carte de décision, puis la note sur le solde et les boutons. */
export function Decision({
  retour,
  vente,
  decision,
  note,
  children,
}: {
  retour: string;
  vente: string;
  decision: "stock" | "defectueux" | null;
  note: string;
  /** La déclaration du vendeur, à gauche. */
  children: React.ReactNode;
}) {
  const [etat, action, enCours] = useActionState(repondre.bind(null, retour), {});
  const [choisi, setChoisi] = useState<string>(decision ?? "defectueux");
  return (
    <form action={action} className="mt-4 grid gap-4">
      <div className="grid gap-4 md:grid-cols-2">
        {children}
        <fieldset className={cn(CADRE, "grid content-start gap-3 p-4")} disabled={decision !== null}>
          <legend className="sr-only">Décision sur l&apos;article</legend>
          <p aria-hidden className="font-bold">
            Décision sur l&apos;article
          </p>
          {CHOIX.map(({ code, nom, effet, Icone, teinte }) => (
            <label
              key={code}
              className={cn(
                "flex cursor-pointer items-center gap-3 rounded-lg border p-4 has-focus-visible:ring-3 has-focus-visible:ring-ring/50",
                choisi === code && teinte === "rouge" && cn(TEINTES.rouge, "border-current"),
                choisi === code && teinte === "vert" && cn(TEINTES.vert, "border-current"),
              )}
            >
              <input
                type="radio"
                name="choix"
                value={code}
                checked={choisi === code}
                onChange={() => setChoisi(code)}
                className="sr-only"
              />
              <Icone aria-hidden className={cn("size-5 shrink-0", choisi !== code && "text-accent-foreground")} />
              <span className="min-w-0 text-sm">
                <span className="block font-semibold">{nom}</span>
                <span className="text-muted-foreground">{effet}</span>
              </span>
            </label>
          ))}
        </fieldset>
      </div>
      <Note>{note}</Note>
      <div className="flex flex-wrap justify-end gap-3">
        <Link href={`/ventes/${vente}`} className={cn(buttonVariants({ variant: "outline" }), BOUTON_PAGE)}>
          <ReceiptText aria-hidden />
          Consulter la vente
        </Link>
        {decision === null && (
          <Button type="submit" disabled={enCours} className={BOUTON_PAGE}>
            <Check aria-hidden />
            Valider la décision
          </Button>
        )}
      </div>
      <Erreur texte={etat.erreur} />
    </form>
  );
}
