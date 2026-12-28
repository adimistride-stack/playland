import { randomInt } from "node:crypto";
import type { SupabaseClient } from "@supabase/supabase-js";
import { lireIdentifiant } from "./identifiant";

export type Vendeur = {
  id: string;
  nom: string;
  actif: boolean;
  mot_de_passe_provisoire: boolean;
  telephone: string | null;
  email: string | null;
  point_de_vente: string | null;
};
export type Saisie = { nom: string; telephone: string; email: string; pointDeVente: string };
export type Resultat = { erreur: string } | { motDePasse: string };
type ServiceDesComptes = SupabaseClient["auth"]["admin"];

const ECHEC = "Le serveur n'a pas répondu comme prévu. Vérifiez la liste, puis réessayez.";
const delai = () => AbortSignal.timeout(10_000);

export async function listerVendeurs(serveur: SupabaseClient): Promise<Vendeur[]> {
  const { data, error } = await serveur.rpc("lister_vendeurs").abortSignal(delai());
  if (error) throw new Error(`Lecture des vendeurs : ${error.message}`);
  return data;
}

export function lireSaisie(formulaire: FormData): Saisie {
  const champ = (nom: string) => String(formulaire.get(nom) ?? "").trim();
  return {
    nom: champ("nom"),
    telephone: champ("telephone"),
    email: champ("email"),
    pointDeVente: champ("point-de-vente"),
  };
}

/** À recopier à la main sur un téléphone : ni 0, o, 1, i, l, ni majuscule, ni signe. */
export function motDePasseProvisoire(): string {
  const signes = "abcdefghjkmnpqrstuvwxyz23456789";
  return Array.from({ length: 10 }, () => signes[randomInt(signes.length)]).join("");
}

export async function creerVendeur(
  serveur: SupabaseClient,
  comptes: ServiceDesComptes,
  saisie: Saisie,
): Promise<Resultat> {
  const { nom, pointDeVente } = saisie;
  if (!nom || !pointDeVente) return { erreur: "Remplissez le nom, le téléphone et le point de vente." };
  if (nom.length > 80) return { erreur: "Le nom fait 80 caractères au plus." };
  const telephone = lireIdentifiant(saisie.telephone);
  if (!telephone || !("phone" in telephone)) {
    return { erreur: "Entrez le téléphone avec l'indicatif du pays, par exemple +237 6 00 00 00 00." };
  }
  const email = saisie.email ? lireIdentifiant(saisie.email) : {};
  if (!email || "phone" in email) return { erreur: "L'e-mail n'est pas valide." };

  const motDePasse = motDePasseProvisoire();
  const { data, error } = await comptes.createUser({
    ...telephone,
    ...email,
    password: motDePasse,
    phone_confirm: true,
    email_confirm: "email" in email,
  });
  if (error) {
    if (error.code === "phone_exists") return { erreur: "Ce numéro est déjà celui d'un autre compte." };
    if (error.code === "email_exists") return { erreur: "Cet e-mail est déjà celui d'un autre compte." };
    if (error.code === "validation_failed") return { erreur: "Le téléphone ou l'e-mail n'est pas valide." };
    return { erreur: ECHEC };
  }

  const profil = await serveur
    .rpc("creer_vendeur", { compte: data.user.id, nom, point_de_vente: pointDeVente })
    .abortSignal(delai());
  if (!profil.error) return { motDePasse };
  // Libère le numéro. Si le profil a tout de même été écrit, la base refuse cette suppression.
  await comptes.deleteUser(data.user.id);
  return { erreur: ECHEC };
}

/** Rend un message à afficher, ou null si c'est fait. */
export async function activerVendeur(serveur: SupabaseClient, compte: string, actif: boolean): Promise<string | null> {
  const { error } = await serveur.rpc("activer_vendeur", { compte, actif }).abortSignal(delai());
  return error ? ECHEC : null;
}

export async function reinitialiserMotDePasse(
  serveur: SupabaseClient,
  comptes: ServiceDesComptes,
  compte: string,
): Promise<Resultat> {
  // La clé du service ouvre tous les comptes : ne viser qu'un vendeur, jamais un administrateur.
  const vendeurs = await listerVendeurs(serveur);
  if (!vendeurs.some(({ id }) => id === compte)) return { erreur: "Ce vendeur n'existe pas." };
  const motDePasse = motDePasseProvisoire();
  const { error } = await comptes.updateUserById(compte, { password: motDePasse });
  if (error) return { erreur: ECHEC };
  // Après le changement : c'est lui qui lève l'obligation dans la base.
  const suite = await serveur.rpc("imposer_changement_mot_de_passe", { compte }).abortSignal(delai());
  return suite.error ? { erreur: ECHEC } : { motDePasse };
}
