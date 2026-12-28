import "server-only";
import { createServerClient } from "@supabase/ssr";
import { cookies } from "next/headers";
import { cookiesDeSession, reglages } from "./session";

/** Client du compte connecté : la RLS s'applique. Un nouveau client par requête. */
export async function serveur() {
  const magasin = await cookies();
  return createServerClient(...reglages(), {
    cookieOptions: cookiesDeSession,
    cookies: {
      getAll: () => magasin.getAll(),
      setAll: (aPoser) => {
        try {
          aPoser.forEach(({ name, value, options }) => magasin.set(name, value, options));
        } catch {
          // Une page ne peut pas écrire de cookie : proxy.ts a déjà renouvelé la session.
        }
      },
    },
  });
}
