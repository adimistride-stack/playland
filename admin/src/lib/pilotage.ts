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
};
export type Analyse = {
  devise: string;
  lignes: LigneAnalyse[];
  /** Coût des produits perdus, volés ou défectueux, par jour (F39). */
  pertes: { jour: string; cout: number }[];
  invendus: { modele: string; nom: string; stock: number }[];
};
export type ValeurStock = { devise: string; valeur: number; pieces: number; inconnus: number };
export type Groupe = Totaux & { id: string; nom: string };

export const PERIODES = { jour: "Aujourd'hui", semaine: "Cette semaine", mois: "Ce mois", dates: "Dates au choix" };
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

/** Le lundi de la semaine. */
export function debutSemaine(jour: string) {
  const date = enDate(jour);
  date.setUTCDate(date.getUTCDate() - ((date.getUTCDay() + 6) % 7));
  return enJour(date);
}

/** Ce que demande l'adresse ; le mois en cours si elle ne dit rien d'exploitable. */
export function lirePeriode(periode = "", debut = "", fin = "", jour = aujourdhui()): Periode {
  if (periode === "jour") return { periode, debut: jour, fin: jour };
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

export async function lireValeurStock(serveur: SupabaseClient): Promise<ValeurStock> {
  const { data, error } = await serveur.rpc("valeur_stock").abortSignal(delai());
  if (error) throw new Error(`Lecture de la valeur du stock : ${error.message}`);
  return data;
}
