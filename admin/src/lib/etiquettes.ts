import type { SupabaseClient } from "@supabase/supabase-js";
import { lireEnvoi, lireTout, nomDuModele } from "./envois";
import type { Etiquette } from "./planche-pdf";

export type Planche = { id: string; cree_le: string; nombre: number };
export const LIBRES_MAX = 500;

const delai = () => AbortSignal.timeout(20_000);

type Ligne = { code: string; marque: string | null; nom: string | null };

async function lire(serveur: SupabaseClient, colonne: "envoi" | "planche" | "code", valeur: string): Promise<Etiquette[]> {
  const lignes = await lireTout<Ligne>((de, a) =>
    serveur
      .from("etiquette_imprimable")
      .select("code, marque, nom")
      .eq(colonne, valeur)
      .order("marque")
      .order("nom")
      .order("code")
      .range(de, a)
      .abortSignal(delai()),
  );
  return lignes.map(({ code, marque, nom }) => ({ code, modele: marque && nom ? nomDuModele({ marque, nom }) : "" }));
}

async function codeAccessoire(serveur: SupabaseClient, modele: string): Promise<string> {
  const { data, error } = await serveur.rpc("code_accessoire", { modele }).abortSignal(delai());
  if (error) throw new Error(`Code d'un accessoire : ${error.message}`);
  return data;
}

/** Une étiquette par téléphone attendu, et une par accessoire si on les demande. */
export async function etiquettesDeLEnvoi(serveur: SupabaseClient, id: string, accessoires: boolean): Promise<Etiquette[]> {
  const envoi = await lireEnvoi(serveur, id);
  if (!envoi) return [];
  if (envoi.statut === "preparation") {
    const { error } = await serveur.rpc("preparer_etiquettes", { envoi: id }).abortSignal(delai());
    if (error) throw new Error(`Préparation des étiquettes : ${error.message}`);
  }
  const etiquettes = await lire(serveur, "envoi", id);
  if (!accessoires) return etiquettes;
  for (const { modele, quantite } of envoi.lignes.filter((ligne) => ligne.modele.suivi === "quantite")) {
    const code = await codeAccessoire(serveur, modele.id);
    etiquettes.push(...Array.from({ length: quantite }, () => ({ code, modele: nomDuModele(modele) })));
  }
  return etiquettes;
}

export const etiquettesDeLaPlanche = (serveur: SupabaseClient, id: string) => lire(serveur, "planche", id);

/** Une étiquette abîmée se réimprime avec le même code (F54). */
export const etiquetteDuCode = (serveur: SupabaseClient, code: string) =>
  lire(serveur, "code", code.trim().toUpperCase());

export async function etiquettesDAccessoire(
  serveur: SupabaseClient,
  id: string,
  nombre: number,
): Promise<Etiquette[]> {
  const { data, error } = await serveur
    .from("modele")
    .select("marque, nom")
    .eq("id", id)
    .eq("suivi", "quantite")
    .abortSignal(delai())
    .maybeSingle();
  if (error && error.code !== "22P02") throw new Error(`Lecture de l'accessoire : ${error.message}`);
  if (!data) return [];
  const code = await codeAccessoire(serveur, id);
  return Array.from({ length: nombre }, () => ({ code, modele: nomDuModele(data) }));
}

/** Les planches préparées à l'avance, la dernière d'abord. */
export async function lirePlanches(serveur: SupabaseClient): Promise<Planche[]> {
  const planches = await lireTout((de, a) =>
    serveur
      .from("planche")
      .select("id, cree_le, etiquettes:etiquette(count)")
      .is("envoi", null)
      .order("cree_le", { ascending: false })
      .range(de, a)
      .abortSignal(delai())
      .overrideTypes<{ id: string; cree_le: string; etiquettes: { count: number }[] }[], { merge: false }>(),
  );
  return planches.map(({ id, cree_le, etiquettes }) => ({ id, cree_le, nombre: etiquettes[0]?.count ?? 0 }));
}

export function lireNombreEtiquettes(saisie: string | null): number | null {
  const nombre = /^\d{1,3}$/.test(saisie?.trim() ?? "") ? Number(saisie) : 0;
  return nombre >= 1 && nombre <= LIBRES_MAX ? nombre : null;
}

/** Rend un message à afficher, ou null si les étiquettes sont prêtes. */
export async function preparerEtiquettesLibres(serveur: SupabaseClient, saisie: string): Promise<string | null> {
  const quantite = lireNombreEtiquettes(saisie);
  if (!quantite) return `Donnez un nombre de 1 à ${LIBRES_MAX}.`;
  const { error } = await serveur.rpc("preparer_etiquettes_libres", { quantite }).abortSignal(delai());
  return error ? "Les étiquettes n'ont pas pu être préparées. Réessayez." : null;
}
