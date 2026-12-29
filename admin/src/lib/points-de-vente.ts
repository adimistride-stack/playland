import type { SupabaseClient } from "@supabase/supabase-js";
import { PAYS } from "./pays";

export type Saisie = { nom: string; ville: string; pays: string; devise: string };
export type PointDeVente = Saisie & { id: string };

export async function lirePointsDeVente(serveur: SupabaseClient): Promise<PointDeVente[]> {
  const { data, error } = await serveur
    .from("point_de_vente")
    .select("id, nom, ville, pays, devise")
    .is("retire_le", null)
    .order("nom")
    .abortSignal(AbortSignal.timeout(10_000));
  if (error) throw new Error(`Lecture des points de vente : ${error.message}`);
  return data;
}

export function lireSaisie(formulaire: FormData): Saisie {
  const champ = (nom: keyof Saisie) => String(formulaire.get(nom) ?? "").trim();
  return { nom: champ("nom"), ville: champ("ville"), pays: champ("pays"), devise: champ("devise") };
}

/** Rend un message à afficher, ou null si le point de vente est créé. */
export async function creerPointDeVente(serveur: SupabaseClient, saisie: Saisie): Promise<string | null> {
  if (!saisie.nom || !saisie.ville || !saisie.devise || !PAYS.some(({ code }) => code === saisie.pays)) {
    return "Remplissez le nom, la ville, le pays et la devise.";
  }
  if (saisie.nom.length > 80 || saisie.ville.length > 80) return "Le nom et la ville font 80 caractères au plus.";
  const { error } = await serveur
    .from("point_de_vente")
    .insert(saisie)
    .abortSignal(AbortSignal.timeout(10_000));
  if (!error) return null;
  if (error.code === "23505") return `Un point de vente s'appelle déjà « ${saisie.nom} ».`;
  return "Le point de vente n'a pas pu être enregistré. Réessayez.";
}
