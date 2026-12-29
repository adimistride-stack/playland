import type { SupabaseClient } from "@supabase/supabase-js";
import type { Devise } from "./devises";

export type Prix = { id: string; montant: number; devise: string; debut: string; auteur: { nom: string } | null };
export type PrixActuel = { modele: string; montant: number; devise: string };
export type Converti = { devise: string; montant: number | null };
export type Taux = { devise: string; taux: number; debut: string };
export type TauxPasse = Taux & { id: string; auteur: { nom: string } | null };

const HISTORIQUE_MAX = 50;
const delai = () => AbortSignal.timeout(10_000);

/** Lit « 1 299,90 » et rend « 1299.90 », ou null si ce n'est pas un nombre positif avec assez peu de décimales. */
export function lireNombre(saisie: string, decimales: number): string | null {
  const nombre = saisie.replace(/\s/g, "").replace(",", ".");
  const [, entiers, fraction = ""] = /^(\d{1,11})(?:\.(\d+))?$/.exec(nombre) ?? [];
  return entiers && fraction.length <= decimales && Number(nombre) > 0 ? nombre : null;
}

export function ecrireMontant(montant: number, code: string, devises: Devise[]): string {
  const decimales = devises.find((devise) => devise.code === code)?.decimales ?? 2;
  const nombre = new Intl.NumberFormat("fr-FR", { minimumFractionDigits: decimales, maximumFractionDigits: decimales });
  return `${nombre.format(montant)} ${ecrireCodeDevise(code)}`;
}

/** Les deux francs CFA s'écrivent « FCFA », comme en boutique. */
export const ecrireCodeDevise = (code: string) => (code === "XAF" || code === "XOF" ? "FCFA" : code);

/** « 12 déc. 2026 » */
export function ecrireJourCourt(date: string): string {
  return new Intl.DateTimeFormat("fr-FR", { dateStyle: "medium", timeZone: "Europe/Paris" }).format(new Date(date));
}

/** « 21 déc. · 14:50 » */
export function ecrireMoment(date: string): string {
  const ecrire = (options: Intl.DateTimeFormatOptions) =>
    new Intl.DateTimeFormat("fr-FR", { timeZone: "Europe/Paris", ...options }).format(new Date(date));
  return `${ecrire({ day: "numeric", month: "short" })} · ${ecrire({ hour: "2-digit", minute: "2-digit" })}`;
}

export function ecrireTaux(taux: number): string {
  return new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 6 }).format(taux);
}

/** L'administrateur travaille en Europe, quelle que soit l'heure du serveur. */
export function ecrireDate(date: string): string {
  return new Intl.DateTimeFormat("fr-FR", { dateStyle: "medium", timeStyle: "short", timeZone: "Europe/Paris" }).format(
    new Date(date),
  );
}

export async function lirePrixActuels(serveur: SupabaseClient): Promise<PrixActuel[]> {
  const { data, error } = await serveur.from("prix_actuel").select("modele, montant, devise").abortSignal(delai());
  if (error) throw new Error(`Lecture des prix : ${error.message}`);
  return data;
}

/** Du plus récent au plus ancien : le premier est en vigueur. */
export async function lirePrix(serveur: SupabaseClient, modele: string): Promise<Prix[]> {
  const { data, error } = await serveur
    .from("prix_vente")
    .select("id, montant, devise, debut, auteur:profil(nom)")
    .eq("modele", modele)
    .order("debut", { ascending: false })
    .limit(HISTORIQUE_MAX)
    .abortSignal(delai())
    .overrideTypes<Prix[], { merge: false }>();
  if (error) throw new Error(`Lecture des prix du modèle : ${error.message}`);
  return data;
}

export async function convertirPrix(serveur: SupabaseClient, modele: string): Promise<Converti[]> {
  const { data, error } = await serveur.rpc("prix_convertis", { modele }).abortSignal(delai());
  if (error) throw new Error(`Conversion du prix : ${error.message}`);
  return data;
}

/** Rend un message à afficher, ou null si le prix est enregistré. */
export async function fixerPrix(
  serveur: SupabaseClient,
  modele: string,
  montant: string,
  devise: Devise | undefined,
): Promise<string | null> {
  if (!devise) return "Choisissez la devise du prix.";
  const nombre = lireNombre(montant, devise.decimales);
  if (!nombre) {
    return devise.decimales
      ? `Donnez un prix positif, avec ${devise.decimales} décimales au plus.`
      : `Donnez un prix positif, sans décimales : ${devise.code} n'en a pas.`;
  }
  const { error } = await serveur
    .rpc("fixer_prix", { modele, montant: nombre, devise: devise.code })
    .abortSignal(delai());
  return error ? "Le prix n'a pas pu être enregistré. Réessayez." : null;
}

export async function lireTaux(serveur: SupabaseClient): Promise<Taux[]> {
  const { data, error } = await serveur.from("taux_en_vigueur").select("devise, taux, debut").abortSignal(delai());
  if (error) throw new Error(`Lecture des taux : ${error.message}`);
  return data;
}

export async function lireHistoriqueTaux(serveur: SupabaseClient): Promise<TauxPasse[]> {
  const { data, error } = await serveur
    .from("taux_change")
    .select("id, devise, taux, debut, auteur:profil(nom)")
    .order("debut", { ascending: false })
    .limit(HISTORIQUE_MAX)
    .abortSignal(delai())
    .overrideTypes<TauxPasse[], { merge: false }>();
  if (error) throw new Error(`Lecture de l'historique des taux : ${error.message}`);
  return data;
}

/** Rend un message à afficher, ou null si le taux est enregistré. */
export async function fixerTaux(serveur: SupabaseClient, devise: string, taux: string): Promise<string | null> {
  const nombre = lireNombre(taux, 6);
  if (!nombre) return "Donnez un taux positif, avec 6 décimales au plus.";
  const { error } = await serveur.rpc("fixer_taux", { devise, taux: nombre }).abortSignal(delai());
  return error ? "Le taux n'a pas pu être enregistré. Réessayez." : null;
}

export async function lireDeviseReference(serveur: SupabaseClient): Promise<string> {
  const { data, error } = await serveur.from("reglage").select("devise_reference").abortSignal(delai()).single();
  if (error) throw new Error(`Lecture de la devise de référence : ${error.message}`);
  return data.devise_reference;
}

/** Rend un message à afficher, ou null si le choix est enregistré. */
export async function choisirDeviseReference(serveur: SupabaseClient, devise: string): Promise<string | null> {
  const { error } = await serveur.rpc("choisir_devise_reference", { devise }).abortSignal(delai());
  return error ? "La devise de référence n'a pas pu être enregistrée. Réessayez." : null;
}
