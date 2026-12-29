import type { SupabaseClient } from "@supabase/supabase-js";

export type Totaux = {
  quantite: number;
  /** Chiffre d'affaires et bénéfice, dans la devise de référence. */
  ca: number;
  benefice: number;
  /** Articles dont le bénéfice, ou le prix converti, reste inconnu faute de coût ou de taux. */
  sans_benefice: number;
  sans_ca: number;
};
export type LigneAnalyse = Totaux & {
  jour: string;
  modele: string;
  nom: string;
  categorie: string;
  categorie_nom: string;
  vendeur: string;
  vendeur_nom: string;
  point: string;
  point_nom: string;
  /** Les ventes de la ligne, à dédoublonner pour les compter. */
  ventes: string[];
};
export type Analyse = {
  devise: string;
  lignes: LigneAnalyse[];
  /** Coût des produits perdus, volés ou défectueux, par jour (F39). */
  pertes: { jour: string; point: string; categorie: string; cout: number }[];
  /** Coût de la marchandise reçue, par jour et boutique. */
  arrivages: { jour: string; point: string; cout: number }[];
  invendus: { modele: string; nom: string; categorie: string; stock: number; point: string; point_nom: string }[];
};
export type Groupe = Totaux & { id: string; nom: string };

export const PERIODES = {
  jour: "Aujourd'hui",
  "7j": "7 derniers jours",
  "30j": "30 derniers jours",
  "90j": "90 derniers jours",
  semaine: "Cette semaine",
  mois: "Ce mois",
  dates: "Dates au choix",
};
export type Periode = { periode: keyof typeof PERIODES; debut: string; fin: string };

const delai = () => AbortSignal.timeout(10_000);
const DATE = /^20[2-9]\d-\d{2}-\d{2}$/;
const enDate = (jour: string) => new Date(`${jour}T00:00:00Z`);
const enJour = (date: Date) => date.toISOString().slice(0, 10);
const valable = (jour: string) => DATE.test(jour) && !Number.isNaN(enDate(jour).getTime()) && enJour(enDate(jour)) === jour;

/** Le jour de l'administrateur, qui travaille en Europe. */
export function aujourdhui(maintenant = new Date()) {
  return new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Paris" }).format(maintenant);
}

export const debutMois = (jour: string) => `${jour.slice(0, 8)}01`;

/** Le jour situé `n` jours avant. */
export function ilYA(jour: string, n: number) {
  const date = enDate(jour);
  date.setUTCDate(date.getUTCDate() - n);
  return enJour(date);
}

/** Le lundi de la semaine. */
export function debutSemaine(jour: string) {
  const date = enDate(jour);
  date.setUTCDate(date.getUTCDate() - ((date.getUTCDay() + 6) % 7));
  return enJour(date);
}

/** Ce que demande l'adresse ; le mois en cours si elle ne dit rien d'exploitable. */
export function lirePeriode(periode = "", debut = "", fin = "", jour = aujourdhui()): Periode {
  if (periode === "jour") return { periode, debut: jour, fin: jour };
  if (periode === "7j" || periode === "30j" || periode === "90j") {
    return { periode, debut: ilYA(jour, parseInt(periode) - 1), fin: jour };
  }
  if (periode === "semaine") return { periode, debut: debutSemaine(jour), fin: jour };
  if (periode === "dates" && valable(debut) && valable(fin)) {
    const [premier, dernier] = [debut, fin].sort();
    return { periode, debut: premier, fin: dernier };
  }
  return { periode: "mois", debut: debutMois(jour), fin: jour };
}

export const perdu = (pertes: Analyse["pertes"], depuis = "") =>
  pertes.reduce((total, { jour, cout }) => (jour >= depuis ? total + cout : total), 0);

export function totaliser(lignes: Totaux[]): Totaux {
  const totaux = { quantite: 0, ca: 0, benefice: 0, sans_benefice: 0, sans_ca: 0 };
  for (const ligne of lignes) {
    for (const cle of Object.keys(totaux) as (keyof Totaux)[]) totaux[cle] += ligne[cle];
  }
  return totaux;
}

/**
 * Le bénéfice rapporté au coût (20 pour 100 gagnés sur 100 mille payés), et non son montant.
 * Rien tant qu'un coût ou un taux manque : le pourcentage serait faux.
 */
export function rentabilite({ ca, benefice, sans_benefice, sans_ca }: Totaux): number | null {
  const cout = ca - benefice;
  return sans_benefice || sans_ca || cout <= 0 ? null : benefice / cout;
}

export const nbVentes = (lignes: LigneAnalyse[]) => new Set(lignes.flatMap(({ ventes }) => ventes)).size;

/** Un montant sans centimes, avec la monnaie comme on la dit : « 91 522 € », « 515 000 FCFA ». */
export function argent(montant: number, devise: string): string {
  const nom = devise === "EUR" ? "€" : devise === "XAF" || devise === "XOF" ? "FCFA" : devise;
  return `${new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 0 }).format(montant)} ${nom}`;
}

/**
 * La valeur du stock à la fin de chaque jour, retracée depuis celle d'aujourd'hui : on retire ce qui
 * est arrivé ensuite, on rend ce qui est sorti (vendu ou perdu). `mouvements` : arrivé moins sorti.
 */
export function retracerStock(valeur: number, jours: string[], mouvements: { jour: string; cout: number }[]) {
  return jours.map((jour) => mouvements.reduce((v, m) => (m.jour > jour ? v - m.cout : v), valeur));
}

/** Les totaux par produit, catégorie, vendeur ou boutique. */
export function grouper(lignes: LigneAnalyse[], cle: (ligne: LigneAnalyse) => [id: string, nom: string]): Groupe[] {
  const groupes = new Map<string, { nom: string; lignes: LigneAnalyse[] }>();
  for (const ligne of lignes) {
    const [id, nom] = cle(ligne);
    const groupe = groupes.get(id) ?? { nom, lignes: [] };
    groupe.lignes.push(ligne);
    groupes.set(id, groupe);
  }
  return [...groupes].map(([id, groupe]) => ({ id, nom: groupe.nom, ...totaliser(groupe.lignes) }));
}

/** Une barre par jour, ou par mois au-delà de deux mois ; les jours sans vente restent à zéro. */
export function evolution(lignes: LigneAnalyse[], debut: string, fin: string) {
  const parMois = (enDate(fin).getTime() - enDate(debut).getTime()) / 86_400_000 > 62;
  const cle = (jour: string) => (parMois ? jour.slice(0, 7) : jour);
  const ecrire = new Intl.DateTimeFormat("fr-FR", {
    timeZone: "UTC",
    ...(parMois ? { month: "short", year: "numeric" } : { day: "numeric", month: "short" }),
  });
  const points = new Map<string, { cle: string; libelle: string; lignes: LigneAnalyse[] }>();
  for (const date = enDate(debut); enJour(date) <= fin; date.setUTCDate(date.getUTCDate() + 1)) {
    const c = cle(enJour(date));
    if (!points.has(c)) points.set(c, { cle: c, libelle: ecrire.format(date), lignes: [] });
  }
  for (const ligne of lignes) points.get(cle(ligne.jour))?.lignes.push(ligne);
  return [...points.values()].map(({ lignes: siennes, ...point }) => ({ ...point, ...totaliser(siennes) }));
}

export async function analyser(serveur: SupabaseClient, debut: string, fin: string): Promise<Analyse> {
  const { data, error } = await serveur.rpc("analyser", { debut, fin }).abortSignal(delai());
  if (error) throw new Error(`Lecture des analyses : ${error.message}`);
  return data;
}
