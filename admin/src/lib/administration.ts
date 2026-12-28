import "server-only";
import { createClient } from "@supabase/supabase-js";
import { reglages } from "./session";

/**
 * Service des comptes, avec la clé qui passe outre la RLS. À n'appeler qu'après
 * exigerAdministrateur(), et seulement pour ce que le client du compte connecté ne peut pas faire.
 */
export function serviceDesComptes() {
  const cle = process.env.SERVICE_ROLE_KEY;
  if (!cle) throw new Error("SERVICE_ROLE_KEY est requis, voir .env.example.");
  const [url] = reglages();
  return createClient(url, cle, { auth: { persistSession: false, autoRefreshToken: false } }).auth.admin;
}
