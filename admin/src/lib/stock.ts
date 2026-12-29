import type { SupabaseClient } from "@supabase/supabase-js";

export const STATUTS_TELEPHONE = {
  en_transit: "En transit",
  en_stock: "En stock",
  vendu: "Vendu",
  retourne: "Retourné",
  defectueux: "Défectueux",
  perdu: "Perdu ou volé",
};
type Statut = keyof typeof STATUTS_TELEPHONE;

export type StockPoint = {
  point: string;
  nom: string;
  disponible: number;
  telephones: { code: string; imeis: string[] }[];
};
export type StockModele = {
  modele: string;
  nom: string;
  categorie: string;
  categorie_parente: string | null;
  categorie_nom: string;
  par_unite: boolean;
  seuil: number | null;
  points: StockPoint[];
};
export type Telephone = {
  code: string;
  modele: string;
  point: string;
  envoi: string;
  reference: string;
  statut: Statut;
  imeis: string[];
  statuts: { statut: Statut; le: string }[];
};

const delai = () => AbortSignal.timeout(10_000);

export async function consulterStock(serveur: SupabaseClient): Promise<StockModele[]> {
  const { data, error } = await serveur.rpc("consulter_stock").abortSignal(delai());
  if (error) throw new Error(`Lecture du stock : ${error.message}`);
  return data;
}

/** Une partie du code interne ou de l'IMEI, quatre caractères au moins. */
export async function chercherTelephone(serveur: SupabaseClient, recherche: string): Promise<Telephone[]> {
  const { data, error } = await serveur.rpc("chercher_telephone", { recherche }).abortSignal(delai());
  if (error) throw new Error(`Recherche d'un téléphone : ${error.message}`);
  return data;
}

/** Une catégorie principale comprend ses sous-catégories. */
export function filtrerStock(stock: StockModele[], { point, categorie }: { point?: string; categorie?: string }) {
  return stock
    .filter((m) => !categorie || m.categorie === categorie || m.categorie_parente === categorie)
    .map((m) => ({ ...m, points: m.points.filter((p) => !point || p.point === point) }))
    .filter(({ points }) => points.length > 0);
}

/** Les boutiques passées sous le seuil de leur modèle (F31). */
export function stockFaible(stock: StockModele[]) {
  return stock.flatMap(({ modele, nom, seuil, points }) =>
    points
      .filter(({ disponible }) => seuil !== null && disponible < seuil)
      .map(({ point, nom: boutique, disponible }) => ({ modele, nom, point, boutique, disponible, seuil: seuil! })),
  );
}

/** Rend un message à afficher, ou null si le seuil est enregistré. Vide : aucune alerte. */
export async function choisirSeuil(serveur: SupabaseClient, modele: string, saisie: string) {
  const texte = saisie.trim();
  if (texte && !/^[1-9]\d{0,4}$/.test(texte) && texte !== "100000") return "Donnez un nombre de 1 à 100 000, ou rien.";
  const { error } = await serveur
    .rpc("choisir_seuil", { modele, seuil: texte ? Number(texte) : null })
    .abortSignal(delai());
  if (!error) return null;
  return error.code === "P0001" ? error.message : "L'enregistrement a échoué. Réessayez.";
}
