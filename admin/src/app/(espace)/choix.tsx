"use client";

import { ChevronDown } from "lucide-react";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { useActionState } from "react";
import { Button } from "@/components/ui/button";

export type EtatChoix = { erreur?: string };

/** Des boutons qui répondent chacun à la même question. Le premier est le choix courant. */
export function Choix({
  action,
  choix,
}: {
  action: (etat: EtatChoix, formulaire: FormData) => Promise<EtatChoix>;
  choix: { code: string; nom: string }[];
}) {
  const [etat, repondre, enCours] = useActionState(action, {});
  return (
    <form action={repondre} className="grid gap-2">
      <div className="flex flex-wrap gap-2">
        {choix.map(({ code, nom }, rang) => (
          <Button
            key={code}
            type="submit"
            name="choix"
            value={code}
            variant={rang === 0 ? "default" : "outline"}
            disabled={enCours}
            className="h-10 px-4 md:h-9"
          >
            {nom}
          </Button>
        ))}
      </div>
      {etat.erreur && (
        <p role="alert" className="text-sm font-semibold text-destructive">
          {etat.erreur}
        </p>
      )}
    </form>
  );
}

/** La liste d'un filtre de page : le choix se lit dans l'adresse et s'applique tout de suite. */
export function Filtre({
  nom,
  libelle,
  choix,
  valeur,
  Icone,
}: {
  nom: string;
  libelle: string;
  choix: { code: string; nom: string }[];
  valeur: string;
  Icone?: React.ReactNode;
}) {
  const chemin = usePathname();
  const parametres = useSearchParams();
  const router = useRouter();
  return (
    <label className="relative flex h-10 min-w-0 items-center gap-2 rounded-lg border bg-card pr-8 pl-3 text-sm font-semibold shadow-xs focus-within:ring-3 focus-within:ring-ring/50 md:h-9">
      {Icone}
      <select
        aria-label={libelle}
        value={valeur}
        onChange={(e) => {
          const suite = new URLSearchParams(parametres);
          if (e.target.value) suite.set(nom, e.target.value);
          else suite.delete(nom);
          router.push(`${chemin}?${suite}`, { scroll: false });
        }}
        // La flèche dessinée à droite reste cliquable : la liste couvre tout le bouton.
        className="field-sizing-content max-w-52 min-w-0 cursor-pointer appearance-none truncate bg-transparent outline-none"
      >
        {choix.map(({ code, nom: texte }) => (
          <option key={code} value={code}>
            {texte}
          </option>
        ))}
      </select>
      <ChevronDown aria-hidden className="pointer-events-none absolute right-2.5 size-4" />
    </label>
  );
}
