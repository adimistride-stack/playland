import type { SupabaseClient } from "@supabase/supabase-js";
import type { AAjouter } from "./ajout";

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
  /** Ce qui est en route vers cette boutique. */
  transit: number;
  telephones: { code: string; imeis: string[] }[];
};
export type StockModele = {
  modele: string;
  nom: string;
  description: string;
  photo: string | null;
  categorie: string;
  categorie_parente: string | null;
  categorie_nom: string;
  par_unite: boolean;
  seuil: number | null;
  points: StockPoint[];
};
export type Passage = { statut: Statut; le: string; reference: string; point: string };
export type Telephone = {
  code: string;
  modele_id: string;
  modele: string;
  description: string;
  photo: string | null;
  point_id: string;
  point: string;
  envoi: string;
  reference: string;
  statut: Statut;
  imeis: string[];
  etiquette_le: string | null;
  statuts: Passage[];
};

export const ETATS = {
  disponible: "Disponible",
  faible: "Stock faible",
  epuise: "Épuisé",
};
export type Etat = keyof typeof ETATS;

/** Une ligne de la liste : les boutiques montrées s'additionnent, une seule sous le seuil suffit à alerter. */
export function lignesStock(stock: StockModele[]) {
  return stock.map((modele) => {
    const somme = (champ: "disponible" | "transit") => modele.points.reduce((total, p) => total + p[champ], 0);
    const disponible = somme("disponible");
    const etat: Etat =
      modele.seuil !== null && modele.points.some((p) => p.disponible < modele.seuil!)
        ? "faible"
        : disponible === 0
          ? "epuise"
          : "disponible";
    return { ...modele, disponible, transit: somme("transit"), etat };
  });
}

/** « Douala · Akwa » se dit « Akwa » quand la ville est entendue. */
export const nomCourt = (point: string) => point.split("·").at(-1)!.trim();

/** L'histoire d'un téléphone, le plus récent d'abord. */
export function histoire({ statuts, etiquette_le }: Pick<Telephone, "statuts" | "etiquette_le">) {
  const passages = statuts.map(({ statut, le, reference, point }) => ({
    le,
    texte:
      statut === "en_transit"
        ? `En transit · ${reference}`
        : statut === "en_stock" || statut === "vendu"
          ? `${STATUTS_TELEPHONE[statut]} à ${nomCourt(point)}`
          : STATUTS_TELEPHONE[statut],
  }));
  return etiquette_le ? [...passages, { le: etiquette_le, texte: "Étiquette créée" }] : passages;
}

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

export type Fiche = { code: string; batterie: number | null; etat: string | null; remarque: string | null };

export type PrixUnite = { code: string; montant: number; devise: string };

export async function lirePrixUnites(serveur: SupabaseClient, codes: string[]): Promise<PrixUnite[]> {
  if (codes.length === 0) return [];
  const { data, error } = await serveur.from("prix_unite").select("*").in("code", codes).abortSignal(delai());
  if (error) throw new Error(`Lecture des prix des téléphones : ${error.message}`);
  return data;
}

export async function lireFiches(serveur: SupabaseClient, codes: string[]): Promise<Fiche[]> {
  if (codes.length === 0) return [];
  const { data, error } = await serveur.from("fiche_telephone").select("*").in("code", codes).abortSignal(delai());
  if (error) throw new Error(`Lecture des fiches : ${error.message}`);
  return data;
}

/** Rend un message à afficher, ou null si la fiche est enregistrée. Un champ vide s'efface. */
export async function decrireTelephone(serveur: SupabaseClient, code: string, saisie: Record<string, string>) {
  const [batterie = "", etat = "", remarque = ""] = ["batterie", "etat", "remarque"].map((c) => saisie[c]?.trim());
  if (batterie && !/^(100|\d{1,2})$/.test(batterie)) return "La batterie se note de 0 à 100.";
  const prix = saisie.prix?.replace(/\s/g, "").replace(",", ".") ?? "";
  if (prix && !(Number(prix) > 0)) return "Donnez un prix de vente positif, ou rien.";
  // Sans prix propre, le téléphone reprend celui de son modèle.
  const ecrit = prix
    ? await serveur.from("prix_unite").upsert({ code, montant: prix, devise: saisie.devise }).abortSignal(delai())
    : await serveur.from("prix_unite").delete().eq("code", code).abortSignal(delai());
  if (ecrit.error) return "L'enregistrement a échoué. Réessayez.";
  const { error } = await serveur
    .from("fiche_telephone")
    .upsert({ code, batterie: batterie ? Number(batterie) : null, etat: etat || null, remarque: remarque || null })
    .abortSignal(delai());
  return error ? "L'enregistrement a échoué. Réessayez." : null;
}

/** F55 : des appareils qu'on a en main entrent en stock sans envoi préparé. */
export async function ajouterAppareils(
  serveur: SupabaseClient,
  point: string,
  appareils: AAjouter[],
  { frais = [], envoyer = false }: { frais?: { nature: string; montant: number; devise: string }[]; envoyer?: boolean } = {},
) {
  const { data, error } = await serveur
    .rpc("ajouter_appareils", { point, appareils, frais, envoyer })
    .abortSignal(AbortSignal.timeout(60_000));
  if (!error) return { ajoutes: data as number };
  return { erreur: error.code === "P0001" ? error.message : "L'ajout a échoué. Réessayez." };
}

/** Deux au plus ; un champ vide s'efface. Rend un message à afficher, ou null. */
export async function saisirImeis(serveur: SupabaseClient, code: string, saisies: string[]) {
  const imeis = saisies.map((saisie) => saisie.replace(/\s/g, "")).filter(Boolean);
  const { error } = await serveur.rpc("saisir_imeis", { code, imeis }).abortSignal(delai());
  if (!error) return null;
  return error.code === "P0001" ? error.message : "L'enregistrement a échoué. Réessayez.";
}

export type Transfert = {
  origine: string;
  destination: string;
  codes: string[];
  accessoires: { modele: string; quantite: number }[];
};

/** F35 : rend l'envoi créé, que la boutique d'arrivée réceptionne comme un arrivage. */
export async function transferer(
  serveur: SupabaseClient,
  transfert: Transfert,
): Promise<{ erreur: string } | { envoi: string }> {
  if (!transfert.origine || !transfert.destination) return { erreur: "Choisissez les deux boutiques." };
  const { data, error } = await serveur.rpc("transferer", transfert).abortSignal(delai());
  if (!error) return { envoi: data };
  return { erreur: error.code === "P0001" ? error.message : "Le transfert a échoué. Réessayez." };
}
