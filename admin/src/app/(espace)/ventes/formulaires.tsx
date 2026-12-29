"use client";

import { Check, CircleAlert } from "lucide-react";
import { useActionState } from "react";
import { Button } from "@/components/ui/button";
import { Texte } from "../champs";
import { repondre } from "./actions";

const BOUTON = "h-10 md:h-9 px-4";

function Erreur({ texte }: { texte?: string }) {
  return (
    texte && (
      <p role="alert" className="text-sm font-semibold text-destructive">
        {texte}
      </p>
    )
  );
}

export function ReponsePrix({ ligne }: { ligne: string }) {
  const [etat, action, enCours] = useActionState(repondre.bind(null, ligne), {});
  return (
    <form action={action} className="grid gap-2">
      <Texte
        nom="reponse"
        id={`reponse-${ligne}`}
        libelle="Réponse au vendeur (facultative)"
        valeur={etat.valeur}
        maxLength={200}
        required={false}
      />
      {/* Inversés à l'écran : la touche Entrée confirme, et « Confirmer » reste à droite. */}
      <div className="flex flex-row-reverse flex-wrap gap-2">
        <Button type="submit" name="choix" value="confirmer" disabled={enCours} className={`${BOUTON} max-md:flex-1`}>
          <Check aria-hidden />
          <span>
            Confirmer<span className="max-md:sr-only"> le prix</span>
          </span>
        </Button>
        <Button
          type="submit"
          name="choix"
          value="contester"
          variant="outline"
          disabled={enCours}
          className={`${BOUTON} text-destructive max-md:flex-1`}
        >
          <CircleAlert aria-hidden className="max-md:hidden" />
          <span>
            Contester<span className="max-md:sr-only"> le prix</span>
          </span>
        </Button>
      </div>
      <Erreur texte={etat.erreur} />
    </form>
  );
}
