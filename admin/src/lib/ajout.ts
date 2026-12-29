export type Appareil = {
  marque: string;
  nom: string;
  batterie: number | null;
  etat: string | null;
  remarque: string | null;
  imei?: string | null;
};

const ETAT = /^(propre|bg|display|bat)(\s*\+\s*(propre|bg|display|bat))*$/i;

/** « XS DE 64GB 55K » : le modèle est « iPhone XS 64GB », le reste une remarque. */
export function lireModele(texte: string) {
  const propre = texte.replace(/\s+/g, " ").trim();
  const coupe = /^(.*?)\s*(?:de\s*(?=\d))?(\d+)\s*(gb|go)\b(.*)$/i.exec(propre);
  const nom = coupe ? `${coupe[1]} ${coupe[2]}GB`.trim() : propre;
  const reste = coupe?.[4].trim() ?? "";
  // Sans marque écrite, « X », « XR », « SE » ou un numéro désignent un iPhone.
  const [premier, ...suite] = nom.split(" ");
  return /^(x|xr|xs|se|\d+)$/i.test(premier) || suite.length === 0 || /^iphone$/i.test(premier)
    ? { marque: "Apple", nom: `iPhone ${nom.replace(/^iphone\s+/i, "")}`, reste }
    : { marque: premier, nom: suite.join(" "), reste };
}

/**
 * Lit un tableau tel qu'un commerçant le tient, sans titres de colonnes : le modèle d'abord, puis
 * dans n'importe quelle case la batterie (« BAT 76% »), l'état (« BG + BAT ») et des remarques.
 * Les lignes marquées « VENDU » ne sont plus en stock.
 */
export function lireTableau(lignes: unknown[][]) {
  const appareils: Appareil[] = [];
  let vendus = 0;
  for (const ligne of lignes) {
    const cases = ligne.map((c) => (c === null || c === undefined ? "" : String(c).trim()));
    const debut = cases.findIndex((c) => /\d\s*(gb|go)\b/i.test(c));
    if (debut < 0) continue;
    if (cases.some((c) => /^vendu/i.test(c))) {
      vendus += 1;
      continue;
    }
    const { marque, nom, reste } = lireModele(cases[debut]);
    let batterie: number | null = null;
    const etats: string[] = [];
    const remarques = [reste];
    for (const [rang, texte] of cases.entries()) {
      if (rang === debut || !texte) continue;
      const charge = /^bat\w*\D{0,3}(\d{1,3})\s*%/i.exec(texte);
      if (charge && Number(charge[1]) <= 100) batterie = Number(charge[1]);
      else if (ETAT.test(texte)) etats.push(texte.toUpperCase());
      else remarques.push(texte);
    }
    appareils.push({
      marque,
      nom,
      batterie,
      etat: etats.join(", ").slice(0, 80) || null,
      remarque: remarques.filter(Boolean).join(", ").slice(0, 500) || null,
    });
  }
  return { appareils, vendus };
}

/** Des cellules copiées dans Excel : une ligne par appareil, les cases séparées par des tabulations. */
export const lireCopie = (texte: string) => lireTableau(texte.split(/\r?\n/).map((ligne) => ligne.split("\t")));

/** Ce qu'attend le serveur ; les prix sont facultatifs. */
export type AAjouter = Appareil & {
  prix_achat?: number | null;
  prix_vente?: number | null;
  devise?: string;
  devise_vente?: string;
  /** Pour un accessoire, compté et non suivi pièce par pièce. */
  quantite?: number;
};

/** « 55 000 » ou « 76,19 ». Null si la saisie est vide ou n'est pas un montant. */
export function lireMontant(saisie: string) {
  const montant = Number(saisie.replace(/\s/g, "").replace(",", "."));
  return montant > 0 ? montant : null;
}

export const etatDe = (ecran: string, coque: string, autre: string) =>
  [ecran && `Écran ${ecran}`, coque && `coque ${coque}`, autre.trim()].filter(Boolean).join(", ").slice(0, 80) || null;
