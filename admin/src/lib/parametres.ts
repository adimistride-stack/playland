import type { SupabaseClient } from "@supabase/supabase-js";
import { lireNombre } from "./prix";

export const DESTINATAIRES = { vendeur: "Compte du vendeur", responsable: "Compte du responsable" };
export type Reglage = {
  devise_reference: string;
  delai_annulation: number;
  destinataire_mobile: keyof typeof DESTINATAIRES;
};

const delai = () => AbortSignal.timeout(10_000);

export async function lireReglage(serveur: SupabaseClient): Promise<Reglage> {
  const { data, error } = await serveur
    .from("reglage")
    .select("devise_reference, delai_annulation, destinataire_mobile")
    .abortSignal(delai())
    .single();
  if (error) throw new Error(`Lecture des réglages : ${error.message}`);
  return data;
}

export async function choisirDestinataire(serveur: SupabaseClient, destinataire: string): Promise<string | null> {
  const { error } = await serveur.rpc("choisir_destinataire_mobile", { destinataire }).abortSignal(delai());
  return error ? "Le destinataire des paiements n'a pas pu être enregistré. Réessayez." : null;
}

/** Un taux qui prend effet à la date donnée, aujourd'hui au plus tôt. */
export async function fixerTauxAu(
  serveur: SupabaseClient,
  devise: string,
  saisie: string,
  effet: string,
): Promise<string | null> {
  // « 655,957 FCFA » : la monnaie écrite dans le champ ne compte pas.
  const nombre = lireNombre(saisie.replace(/[A-Za-z]+\s*$/, ""), 6);
  if (!nombre) return "Donnez un taux positif, avec 6 décimales au plus.";
  const { error } = await serveur.rpc("fixer_taux", { devise, taux: nombre, effet: effet || null }).abortSignal(delai());
  if (!error) return null;
  return error.code === "P0001" ? error.message : "Le taux n'a pas pu être enregistré. Réessayez.";
}

/** « XAF » se dit « FCFA · XAF » ; les autres, code puis nom. */
export function nommerDevise(code: string, libelle: string): string {
  return code === "XAF" || code === "XOF" ? `FCFA · ${code}` : `${code} · ${libelle}`;
}
