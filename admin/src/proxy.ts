import { createServerClient } from "@supabase/ssr";
import { isAuthRetryableFetchError } from "@supabase/supabase-js";
import { NextResponse, type NextRequest } from "next/server";
import { CONNEXION, cookiesDeSession, reglages } from "@/lib/session";

// Renouvelle la session et renvoie les visiteurs vers la connexion. Premier filtre seulement :
// chaque page et chaque action revérifie le compte (lib/compte.ts).
export async function proxy(request: NextRequest) {
  let reponse = NextResponse.next({ request });
  const client = createServerClient(...reglages(), {
    cookieOptions: cookiesDeSession,
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll: (aPoser, enTetes) => {
        aPoser.forEach(({ name, value }) => request.cookies.set(name, value));
        reponse = NextResponse.next({ request });
        aPoser.forEach(({ name, value, options }) => reponse.cookies.set(name, value, options));
        Object.entries(enTetes).forEach(([nom, valeur]) => reponse.headers.set(nom, valeur));
      },
    },
  });
  const { data, error } = await client.auth.getClaims();
  if (data || isAuthRetryableFetchError(error) || request.nextUrl.pathname === CONNEXION) return reponse;
  return NextResponse.redirect(new URL(CONNEXION, request.url));
}

export const config = { matcher: ["/((?!_next|.*\\..*).*)"] };
