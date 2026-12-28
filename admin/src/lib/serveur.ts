import "server-only";
import { createClient } from "@supabase/supabase-js";

export function serveur() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const cle = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !cle) {
    throw new Error("NEXT_PUBLIC_SUPABASE_URL et NEXT_PUBLIC_SUPABASE_ANON_KEY sont requis, voir .env.example.");
  }
  return createClient(url, cle, { auth: { persistSession: false } });
}
