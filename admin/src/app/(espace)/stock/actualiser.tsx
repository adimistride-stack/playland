"use client";

import { useRouter } from "next/navigation";
import { useEffect } from "react";

/** Relit la page : les ventes arrivent pendant qu'on la regarde. */
export function Actualiser() {
  const routeur = useRouter();
  useEffect(() => {
    const minuterie = setInterval(() => document.visibilityState === "visible" && routeur.refresh(), 30_000);
    return () => clearInterval(minuterie);
  }, [routeur]);
  return null;
}
