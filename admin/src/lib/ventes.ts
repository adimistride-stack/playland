import type { SupabaseClient } from "@supabase/supabase-js";

export type LigneVente = {
  id: string;
  quantite: number;
  prix: number;
  prix_catalogue: number | null;
  modele: { marque: string; nom: string };
  unite: { code: string } | null;
  /** Vide tant qu'un taux de change manque. */
  cout: { cout: number; benefice: number; devise: string } | null;
};
export type Vente = {
  id: string;
  devise: string;
  vendue_le: string;
  point: { nom: string };
  vendeur: { nom: string };
  lignes: LigneVente[];
};
type Article = { prix?: unknown; quantite?: unknown };
type Operation = {
  id: string;
  faite_le: string;
  refus: string;
  contenu: { articles?: Article[] };
  auteur: { nom: string; point: { devise: string } | null };
};
export type VenteRefusee = { id: string; faite_le: string; refus: string; vendeur: string; montant: number; devise?: string };

export const VENTES_MAX = 100;
const delai = () => AbortSignal.timeout(10_000);

/** Les dernières ventes, la plus récente d'abord. */
export async function lireVentes(serveur: SupabaseClient): Promise<Vente[]> {
  const { data, error } = await serveur
    .from("vente")
    .select(
      "id, devise, vendue_le, point:point_de_vente(nom), vendeur:profil(nom), " +
        "lignes:ligne_vente(id, quantite, prix, prix_catalogue, modele(marque, nom), unite(code), " +
        "cout:cout_vente(cout, benefice, devise))",
    )
    .order("vendue_le", { ascending: false })
    .order("id")
    .limit(VENTES_MAX)
    .abortSignal(delai())
    .overrideTypes<Vente[], { merge: false }>();
  if (error) throw new Error(`Lecture des ventes : ${error.message}`);
  return data;
}

/** Une vente faite sans Internet puis refusée : l'argent a pu être encaissé. */
export async function lireVentesRefusees(serveur: SupabaseClient): Promise<VenteRefusee[]> {
  const { data, error } = await serveur
    .from("operation")
    .select("id, faite_le, refus, contenu, auteur:profil(nom, point:point_de_vente(devise))")
    .eq("nature", "vente")
    .not("refus", "is", null)
    .order("recue_le", { ascending: false })
    .order("id")
    .limit(VENTES_MAX)
    .abortSignal(delai())
    .overrideTypes<Operation[], { merge: false }>();
  if (error) throw new Error(`Lecture des ventes refusées : ${error.message}`);
  return data.map(({ id, faite_le, refus, contenu, auteur }) => ({
    id,
    faite_le,
    refus,
    vendeur: auteur.nom,
    montant: (contenu.articles ?? []).reduce(
      (total, { prix, quantite }) => total + (Number(prix) || 0) * (Number(quantite ?? 1) || 0),
      0,
    ),
    devise: auteur.point?.devise,
  }));
}
