import { randomInt } from "node:crypto";
import type { SupabaseClient } from "@supabase/supabase-js";
import { lireEmail } from "./identifiant";

export type Vendeur = {
  id: string;
  nom: string;
  actif: boolean;
  mot_de_passe_provisoire: boolean;
  email: string | null;
  point_de_vente: string | null;
  telephone: string | null;
  point: string | null;
};
export type Modification = { nom: string; email: string; telephone: string; pointDeVente: string };
export type Saisie = { nom: string; email: string; pointDeVente: string };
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
  if (!nom || !pointDeVente) return { erreur: "Remplissez le nom, l'e-mail et le point de vente." };
  if (nom.length > 80) return { erreur: "Le nom fait 80 caractères au plus." };
  const email = lireEmail(saisie.email);
  if (!email) return { erreur: "L'e-mail n'est pas valide." };

  const motDePasse = motDePasseProvisoire();
  const { data, error } = await comptes.createUser({
    email,
    password: motDePasse,
    email_confirm: true,
  });
  if (error) {
    if (error.code === "email_exists") return { erreur: "Cet e-mail est déjà celui d'un autre compte." };
    if (error.code === "validation_failed") return { erreur: "L'e-mail n'est pas valide." };
    return { erreur: ECHEC };
  }

  const profil = await serveur
    .rpc("creer_vendeur", { compte: data.user.id, nom, point_de_vente: pointDeVente })
    .abortSignal(delai());
  if (!profil.error) return { motDePasse };
  // Libère l'e-mail. Si le profil a tout de même été écrit, la base refuse cette suppression.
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

/** Rend un message à afficher, ou null si les changements sont enregistrés. */
export async function modifierVendeur(
  serveur: SupabaseClient,
  comptes: ServiceDesComptes,
  compte: string,
  { nom, telephone, pointDeVente, ...saisie }: Modification,
): Promise<string | null> {
  if (!nom || !pointDeVente) return "Remplissez le nom, l'e-mail et le point de vente.";
  if (nom.length > 80) return "Le nom fait 80 caractères au plus.";
  if (telephone && !/^\+?[\d ]{6,20}$/.test(telephone)) return "Le numéro de téléphone n'est pas valide.";
  const email = lireEmail(saisie.email);
  if (!email) return "L'e-mail n'est pas valide.";
  // La clé du service ouvre tous les comptes : ne viser qu'un vendeur.
  const vendeur = (await listerVendeurs(serveur)).find(({ id }) => id === compte);
  if (!vendeur) return "Ce vendeur n'existe pas.";
  if (vendeur.email !== email) {
    const { error } = await comptes.updateUserById(compte, { email, email_confirm: true });
    if (error) return error.code === "email_exists" ? "Cet e-mail est déjà celui d'un autre compte." : ECHEC;
  }
  const { error } = await serveur
    .rpc("modifier_vendeur", { compte, nom, telephone, point_de_vente: pointDeVente })
    .abortSignal(delai());
  return error ? ECHEC : null;
}

/** « +237600000001 » devient « +237 600 000 001 ». */
export function ecrireTelephone(numero: string): string {
  const [, pays, reste] = /^\+(237|225|221)(\d+)$/.exec(numero) ?? [];
  return pays ? `+${pays} ${reste.replace(/(\d{3})(?=\d)/g, "$1 ")}` : numero;
}
