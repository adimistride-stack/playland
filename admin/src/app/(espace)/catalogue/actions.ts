"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { creerCategorie, enregistrerModele, lireModele, lireSaisie, type Saisie } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { fixerPrix, lireNombre } from "@/lib/prix";
import { choisirSeuil } from "@/lib/stock";

export type EtatModele = { erreur?: string; saisie?: Saisie };
export type EtatCategorie = { erreur?: string; cree?: string; nom?: string; parent?: string };

export async function enregistrer(id: string | null, _: EtatModele, formulaire: FormData): Promise<EtatModele> {
  const { client } = await exigerAdministrateur();
  const saisie = lireSaisie(formulaire);
  const photo = formulaire.get("photo");
  const erreur = await enregistrerModele(client, id, saisie, photo instanceof Blob && photo.size ? photo : null);
  if (erreur) return { erreur, saisie };
  revalidatePath("/catalogue");
  const envoi = String(formulaire.get("envoi") ?? "");
  redirect(/^[0-9a-f-]{36}$/.test(envoi) ? `/envois/${envoi}` : id ? `/catalogue?modele=${id}` : "/catalogue");
}

export type EtatFiche = { erreur?: string; fait?: boolean };

/** La fiche de la planche : catégorie, suivi, seuil, code-barres et prix en une fois. */
export async function enregistrerFiche(id: string, _: EtatFiche, formulaire: FormData): Promise<EtatFiche> {
  const { client } = await exigerAdministrateur();
  const champ = (nom: string) => String(formulaire.get(nom) ?? "").trim();
  const [modele, devises] = await Promise.all([lireModele(client, id), lireDevises(client)]);
  if (!modele) return { erreur: "Ce modèle n'existe plus." };
  const devise = devises.find(({ code }) => code === champ("devise"));
  const montant = champ("montant");
  if (montant && (!devise || !lireNombre(montant, devise.decimales))) {
    return { erreur: "Donnez un prix positif, sans plus de décimales que la devise n'en a." };
  }
  const erreur =
    (await enregistrerModele(
      client,
      id,
      {
        marque: modele.marque,
        nom: modele.nom,
        description: modele.description,
        categorie: champ("sous") || champ("categorie"),
        suivi: champ("suivi"),
        codes: champ("codes"),
      },
      null,
    )) ??
    (await choisirSeuil(client, id, champ("seuil").replace(/\s*unités?$/i, ""))) ??
    (montant ? await fixerPrix(client, id, montant, devise) : null);
  revalidatePath("/", "layout");
  return erreur ? { erreur } : { fait: true };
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
