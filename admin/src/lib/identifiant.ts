/** On se connecte avec un e-mail, sans majuscules ni espaces autour. */
export function lireEmail(saisie: string): string | null {
  const texte = saisie.trim().toLowerCase();
  return texte.includes("@") ? texte : null;
}
