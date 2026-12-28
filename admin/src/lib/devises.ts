import type { SupabaseClient } from "@supabase/supabase-js";

export type Devise = { code: string; libelle: string; decimales: number };

export async function lireDevises(serveur: SupabaseClient): Promise<Devise[]> {
  const { data, error } = await serveur
    .from("devise")
    .select("code, libelle, decimales")
    .order("code")
    .abortSignal(AbortSignal.timeout(10_000));
  if (error) throw new Error(`Lecture des devises : ${error.message}`);
  return data;
}
