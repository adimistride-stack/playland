"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { creerCategorie, enregistrerModele, lireSaisie, type Saisie } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { fixerPrix } from "@/lib/prix";
import { choisirSeuil } from "@/lib/stock";

export type EtatModele = { erreur?: string; saisie?: Saisie };
export type EtatPrix = { erreur?: string; fait?: boolean; montant?: string; devise?: string };
export type EtatCategorie = { erreur?: string; cree?: string; nom?: string; parent?: string };

export async function enregistrer(id: string | null, _: EtatModele, formulaire: FormData): Promise<EtatModele> {
  const { client } = await exigerAdministrateur();
  const saisie = lireSaisie(formulaire);
  const photo = formulaire.get("photo");
  const erreur = await enregistrerModele(client, id, saisie, photo instanceof Blob && photo.size ? photo : null);
  if (erreur) return { erreur, saisie };
  revalidatePath("/catalogue");
  const envoi = String(formulaire.get("envoi") ?? "");
  redirect(/^[0-9a-f-]{36}$/.test(envoi) ? `/envois/${envoi}` : "/catalogue");
}

export async function changerPrix(modele: string, _: EtatPrix, formulaire: FormData): Promise<EtatPrix> {
  const { client } = await exigerAdministrateur();
  const montant = String(formulaire.get("montant") ?? "");
  const devise = String(formulaire.get("devise") ?? "");
  const choisie = (await lireDevises(client)).find(({ code }) => code === devise);
  const erreur = await fixerPrix(client, modele, montant, choisie);
  if (erreur) return { erreur, montant, devise };
  revalidatePath("/catalogue", "layout");
  return { fait: true, devise };
}

export type EtatSeuil = { erreur?: string; fait?: boolean; valeur?: string };

export async function changerSeuil(modele: string, _: EtatSeuil, formulaire: FormData): Promise<EtatSeuil> {
  const { client } = await exigerAdministrateur();
  const saisie = String(formulaire.get("seuil") ?? "");
  const erreur = await choisirSeuil(client, modele, saisie);
  if (erreur) return { erreur, valeur: saisie };
  revalidatePath("/", "layout");
  return { fait: true };
}

export async function ajouterCategorie(_: EtatCategorie, formulaire: FormData): Promise<EtatCategorie> {
  const { client } = await exigerAdministrateur();
  const nom = String(formulaire.get("nom") ?? "").trim();
  const parent = String(formulaire.get("parent") ?? "");
  const erreur = await creerCategorie(client, nom, parent);
  if (erreur) return { erreur, nom, parent };
  revalidatePath("/catalogue/categories");
  // La catégorie principale reste choisie : on en saisit souvent plusieurs à la suite.
  return { cree: nom, parent };
}
