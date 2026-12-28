"use server";

import { isAuthRetryableFetchError } from "@supabase/supabase-js";
import { redirect } from "next/navigation";
import { lireCompte } from "@/lib/compte";
import { lireIdentifiant } from "@/lib/identifiant";
import { serveur } from "@/lib/serveur";
import { CONNEXION } from "@/lib/session";

export type EtatConnexion = { erreur?: string; identifiant?: string };

const PANNE = "Le serveur ne répond pas. Vérifiez la connexion Internet, puis réessayez.";

export async function seConnecter(_: EtatConnexion, formulaire: FormData): Promise<EtatConnexion> {
  const saisie = String(formulaire.get("identifiant") ?? "");
  const refuser = (erreur: string) => ({ erreur, identifiant: saisie });

  const identifiant = lireIdentifiant(saisie);
  if (!identifiant) {
    return refuser("Entrez un e-mail, ou un numéro avec l'indicatif du pays, par exemple +237 6 00 00 00 00.");
  }

  const client = await serveur();
  const { data, error } = await client.auth.signInWithPassword({
    ...identifiant,
    password: String(formulaire.get("mot-de-passe") ?? ""),
  });
  if (isAuthRetryableFetchError(error)) return refuser(PANNE);
  if (error?.status === 429) return refuser("Trop de tentatives. Réessayez dans quelques minutes.");
  if (error?.code === "user_banned") return refuser("Ce compte est désactivé.");
  if (error) return refuser("Identifiant ou mot de passe incorrect.");

  const compte = await lireCompte(client, data.user.id).catch(() => undefined);
  if (!compte?.actif || compte.role !== "administrateur") {
    await client.auth.signOut({ scope: "local" });
    if (compte === undefined) return refuser(PANNE);
    if (!compte?.actif) return refuser("Ce compte est désactivé.");
    return refuser("Ce compte est un compte vendeur : utilisez l'application Playland sur Android.");
  }
  redirect("/");
}

export async function seDeconnecter() {
  const client = await serveur();
  await client.auth.signOut({ scope: "local" });
  redirect(CONNEXION);
}
