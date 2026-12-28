export type Identifiant = { email: string } | { phone: string };

/** Le numéro se compare avec l'indicatif du pays : sans lui, deux pays pourraient se confondre. */
export function lireIdentifiant(saisie: string): Identifiant | null {
  const texte = saisie.trim();
  if (texte.includes("@")) return { email: texte.toLowerCase() };
  const numero = texte
    .replace("(0)", "")
    .replace(/[\s().-]/g, "")
    .replace(/^00/, "+");
  return /^\+[1-9]\d{7,14}$/.test(numero) ? { phone: numero.slice(1) } : null;
}
