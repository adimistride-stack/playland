import "server-only";
import { isAuthRetryableFetchError, type SupabaseClient } from "@supabase/supabase-js";
import { redirect } from "next/navigation";
import { cache } from "react";
import { serveur } from "./serveur";
import { CONNEXION } from "./session";

export type Compte = { nom: string; role: "administrateur" | "vendeur"; actif: boolean };

export async function lireCompte(client: SupabaseClient, id: string): Promise<Compte | null> {
  const { data, error } = await client.from("profil").select("nom, role, actif").eq("id", id).maybeSingle();
  if (error) throw new Error(`Lecture du profil : ${error.message}`);
  return data;
}

/** À appeler dans chaque page et chaque action de l'espace. Une seule lecture par requête. */
export const exigerAdministrateur = cache(async () => {
  const client = await serveur();
  const { data, error } = await client.auth.getClaims();
  if (isAuthRetryableFetchError(error)) throw error;
  const compte = data && (await lireCompte(client, data.claims.sub));
  if (!compte?.actif || compte.role !== "administrateur") redirect(CONNEXION);
  return { client, compte };
});
