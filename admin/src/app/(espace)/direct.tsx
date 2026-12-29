"use client";

import Form from "next/form";
import { useEffect, useRef } from "react";

/** Envoie le formulaire un instant après la dernière frappe, sans bouton ni Entrée. */
function useEnvoiDiffere(delai: number) {
  const minuterie = useRef<ReturnType<typeof setTimeout>>(undefined);
  useEffect(() => () => clearTimeout(minuterie.current), []);
  return (formulaire: HTMLFormElement | null) => {
    clearTimeout(minuterie.current);
    // Un formulaire incomplet attend la suite, sans bulle d'erreur.
    minuterie.current = setTimeout(() => formulaire?.checkValidity() && formulaire.requestSubmit(), delai);
  };
}

/** Filtres de dates : ils s'appliquent dès que la saisie est complète. */
export function FormulaireDirect(props: Omit<React.ComponentProps<typeof Form>, "onChange" | "replace" | "scroll">) {
  const envoyer = useEnvoiDiffere(600);
  return <Form {...props} replace scroll={false} onChange={(e) => envoyer(e.currentTarget)} />;
}

export function ChampRecherche({
  recherche,
  ...props
}: { recherche: string } & Omit<React.ComponentProps<"input">, "name" | "type" | "onChange">) {
  const champ = useRef<HTMLInputElement>(null);
  const envoyer = useEnvoiDiffere(300);
  // Le champ suit l'adresse (retour, recherche effacée), sauf pendant qu'on y écrit.
  useEffect(() => {
    if (champ.current && document.activeElement !== champ.current) champ.current.value = recherche;
  }, [recherche]);
  return (
    <input
      {...props}
      ref={champ}
      type="search"
      name="q"
      defaultValue={recherche}
      onChange={(e) => envoyer(e.currentTarget.form)}
    />
  );
}
