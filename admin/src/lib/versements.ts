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
};
export type Versement = {
  id: string;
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
  vendeur: { nom: string };
};

export const VERSEMENTS_MAX = 100;
const delai = () => AbortSignal.timeout(10_000);

export async function lireComptes(serveur: SupabaseClient, debut: string, fin: string): Promise<CompteVendeur[]> {
  const { data, error } = await serveur.rpc("comptes_vendeurs", { debut, fin }).abortSignal(delai());
  if (error) throw new Error(`Lecture des comptes vendeurs : ${error.message}`);
  return data;
}

// `versement` désigne deux fois `profil` : la clé précise laquelle.
const COLONNES =
  "id, montant, devise, date_versement, moyen, devise_due, montant_du, confirme_le, refuse_le, motif_refus, recu, " +
  "vendeur:profil!versement_vendeur_fkey(nom)";

/** Ceux qui attendent une réponse, ou les derniers traités. */
export async function lireVersements(serveur: SupabaseClient, traites: boolean): Promise<Versement[]> {
  const requete = serveur.from("versement").select(COLONNES);
  const filtree = traites
    ? requete.or("confirme_le.not.is.null,refuse_le.not.is.null")
    : requete.is("confirme_le", null).is("refuse_le", null);
  const { data, error } = await filtree
    .order("date_versement", { ascending: false })
    .order("id")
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
