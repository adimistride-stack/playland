import { cn } from "cn";
import { Download, Info } from "lucide-react";
import { buttonVariants } from "@/components/ui/button";
import type { Devise } from "@/lib/devises";
import { ecrireMontant } from "@/lib/prix";
import { BOUTON_PAGE, CADRE, Pastille, TEINTES, type Teinte } from "../panneau";

/* Communs aux planches 07 à 11. */

/** « 11,00 € » et « 515 000 FCFA », comme sur la maquette. */
export const argentDe = (devises: Devise[]) => (montant: number, devise: string) =>
  ecrireMontant(montant, devise, devises).replace(/ EUR$/, " €");

export function Chiffre({
  libelle,
  valeur,
  Icone,
  teinte,
  children,
}: {
  libelle: string;
  valeur: string;
  Icone: React.ElementType;
  teinte: Teinte;
  children?: React.ReactNode;
}) {
  return (
    <section className={cn(CADRE, "grid content-start gap-3 p-4")}>
      <h2 className="flex items-center gap-3 text-sm text-muted-foreground">
        <Pastille Icone={Icone} teinte={teinte} />
        {libelle}
      </h2>
      <p className="text-2xl font-bold break-words">{valeur}</p>
      {children}
    </section>
  );
}

export function Exporter({ href }: { href: string }) {
  return (
    // Un fichier à télécharger : le routeur ne doit pas le charger d'avance.
    <a href={href} download className={cn(buttonVariants({ variant: "outline" }), BOUTON_PAGE)}>
      <Download aria-hidden />
      Exporter
    </a>
  );
}

export function Note({ teinte = "bleu", children }: { teinte?: Teinte; children: React.ReactNode }) {
  return (
    <p className={cn("flex gap-2 rounded-lg p-3 text-sm", TEINTES[teinte])}>
      <Info aria-hidden className="mt-0.5 size-4 shrink-0" />
      <span className="min-w-0 break-words">{children}</span>
    </p>
  );
}

export function Erreur({ texte }: { texte?: string }) {
  return (
    texte && (
      <p role="alert" className="text-sm font-semibold text-destructive">
        {texte}
      </p>
    )
  );
}
