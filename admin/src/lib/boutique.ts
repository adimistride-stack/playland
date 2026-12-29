import { cookies } from "next/headers";

export const COOKIE_BOUTIQUE = "boutique";

// Le point de vente choisi dans l'en-tête ; null pour « Tous les points de vente ».
export async function boutiqueChoisie(): Promise<string | null> {
  const valeur = (await cookies()).get(COOKIE_BOUTIQUE)?.value;
  return valeur && /^[0-9a-f-]{36}$/.test(valeur) ? valeur : null;
}

// Les références affichées, par exemple reference("V", 2842) donne "V-2842".
export function reference(prefixe: "V" | "R" | "VR" | "INV", numero: number): string {
  return `${prefixe}-${String(numero).padStart(4, "0")}`;
}
