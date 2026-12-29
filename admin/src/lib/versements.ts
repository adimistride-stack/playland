import type { SupabaseClient } from "@supabase/supabase-js";
import { PAIEMENTS } from "./ventes";

export const MOYENS = { ...PAIEMENTS, virement: "Virement" };

/** Ce qu'un vendeur a encaissé et remis, dans la devise de sa boutique. */
export type CompteVendeur = {
  vendeur: string;
  nom: string;
  point: string;
  devise: string;
  /** Sur la période demandée, puis depuis le début. */
  encaisse: number;
  encaisse_total: number;
  verse: number;
  point_id: string;
  /** Sur la période : remboursé aux clients par le vendeur, et versé puis confirmé. */
  rembourse: number;
  verse_periode: number;
};
export type Versement = {
  id: string;
  numero: number;
  montant: number;
  devise: string;
  date_versement: string;
  moyen: keyof typeof MOYENS;
  devise_due: string;
  montant_du: number | null;
  confirme_le: string | null;
  refuse_le: string | null;
  motif_refus: string | null;
  recu: boolean;
  vendeur_id: string;
  vendeur: { nom: string };
};

export const statutDe = ({ confirme_le, refuse_le }: Versement) =>
  confirme_le ? (["Confirmé", "vert"] as const) : refuse_le ? (["Refusé", "rouge"] as const) : (["En attente", "orange"] as const);

/**
 * Les trois cartes d'un vendeur. Les encaissements sont les ventes de la période, remboursements non
 * déduits : ils le sont du solde, qui porte sur tout ce qui reste dû.
 */
export function cartes({ encaisse, rembourse, verse_periode, encaisse_total, verse }: CompteVendeur) {
  return { encaissements: encaisse + rembourse, confirmes: verse_periode, du: encaisse_total - verse };
}

/** Null quand la devise diffère : la conversion se fait à la confirmation, au taux du jour du versement. */
export const soldeApres = (compte: CompteVendeur, { devise, devise_due, montant }: Versement) =>
  devise === devise_due ? cartes(compte).du - montant : null;

export const VERSEMENTS_MAX = 100;
const delai = () => AbortSignal.timeout(10_000);

export async function lireComptes(serveur: SupabaseClient, debut: string, fin: string): Promise<CompteVendeur[]> {
  const { data, error } = await serveur.rpc("comptes_vendeurs", { debut, fin }).abortSignal(delai());
  if (error) throw new Error(`Lecture des comptes vendeurs : ${error.message}`);
  return data;
}

// `versement` désigne deux fois `profil` : la clé précise laquelle.
const COLONNES =
  "id, numero, montant, devise, date_versement, moyen, devise_due, montant_du, confirme_le, refuse_le, motif_refus, recu, " +
  "vendeur_id:vendeur, vendeur:profil!versement_vendeur_fkey(nom)";

/** Ceux qui attendent une réponse, ou les derniers traités. */
export async function lireVersements(serveur: SupabaseClient, traites: boolean): Promise<Versement[]> {
  const requete = serveur.from("versement").select(COLONNES);
  const filtree = traites
    ? requete.or("confirme_le.not.is.null,refuse_le.not.is.null")
    : requete.is("confirme_le", null).is("refuse_le", null);
  const { data, error } = await filtree
    .order("date_versement", { ascending: false })
    .order("numero", { ascending: false })
    .limit(VERSEMENTS_MAX)
    .abortSignal(delai())
    .overrideTypes<Versement[], { merge: false }>();
  if (error) throw new Error(`Lecture des versements : ${error.message}`);
  return data;
}

/** Les derniers versements de ces vendeurs, ceux d'une période si elle est donnée. */
export async function lireVersementsDe(
  serveur: SupabaseClient,
  vendeurs: string[],
  periode?: { debut: string; fin: string },
): Promise<Versement[]> {
  let requete = serveur.from("versement").select(COLONNES).in("vendeur", vendeurs);
  if (periode) requete = requete.gte("date_versement", periode.debut).lte("date_versement", periode.fin);
  const { data, error } = await requete
    .order("date_versement", { ascending: false })
    .order("numero", { ascending: false })
    .limit(VERSEMENTS_MAX)
    .abortSignal(delai())
    .overrideTypes<Versement[], { merge: false }>();
  if (error) throw new Error(`Lecture des versements : ${error.message}`);
  return data;
}

/** Rend un message à afficher, ou null si la réponse est enregistrée. */
export async function traiterVersement(serveur: SupabaseClient, versement: string, accepte: boolean, motif: string) {
  if (!accepte && !motif.trim()) return "Indiquez le motif du refus.";
  const { error } = await serveur.rpc("traiter_versement", { versement, accepte, motif }).abortSignal(delai());
  if (!error) return null;
  return error.code === "P0001" ? error.message : "L'enregistrement a échoué. Réessayez.";
}
