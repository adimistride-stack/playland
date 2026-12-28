export const CONNEXION = "/connexion";
export const REPLI_BARRE = "sidebar_state";

// Illisibles en JavaScript : le navigateur ne parle qu'à Next, jamais directement au serveur.
// Même durée que GOTRUE_SESSIONS_INACTIVITY_TIMEOUT, renouvelée à chaque utilisation.
export const cookiesDeSession = {
  httpOnly: true,
  sameSite: "lax",
  secure: process.env.NODE_ENV === "production",
  maxAge: 30 * 24 * 60 * 60,
} as const;

export function reglages(): [url: string, cle: string] {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const cle = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !cle) {
    throw new Error("NEXT_PUBLIC_SUPABASE_URL et NEXT_PUBLIC_SUPABASE_ANON_KEY sont requis, voir .env.example.");
  }
  return [url, cle];
}

/** Cookie du thème choisi : « sombre », ou rien pour le thème clair. */
export const THEME = "theme";
