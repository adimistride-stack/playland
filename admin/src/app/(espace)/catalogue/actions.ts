"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { creerCategorie, enregistrerModele, lireSaisie, type Saisie } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";

export type EtatModele = { erreur?: string; saisie?: Saisie };
export type EtatCategorie = { erreur?: string; cree?: string; nom?: string; parent?: string };

export async function enregistrer(id: string | null, _: EtatModele, formulaire: FormData): Promise<EtatModele> {
  const { client } = await exigerAdministrateur();
  const saisie = lireSaisie(formulaire);
  const photo = formulaire.get("photo");
  const erreur = await enregistrerModele(client, id, saisie, photo instanceof Blob && photo.size ? photo : null);
  if (erreur) return { erreur, saisie };
  revalidatePath("/catalogue");
  redirect("/catalogue");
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
