import { cn } from "cn";
import { TEINTES } from "../panneau";

const COULEURS = [TEINTES.orange, TEINTES.bleu, TEINTES.vert];

/** La même personne garde la même couleur. */
export function Initiales({ nom }: { nom: string }) {
  const lettres = nom.split(/\s+/).map((mot) => mot.charAt(0)).join("").slice(0, 2).toUpperCase();
  const rang = [...nom].reduce((total, c) => total + c.charCodeAt(0), 0) % COULEURS.length;
  return (
    <span aria-hidden className={cn("flex size-9 shrink-0 items-center justify-center rounded-full text-xs font-bold", COULEURS[rang])}>
      {lettres}
    </span>
  );
}
