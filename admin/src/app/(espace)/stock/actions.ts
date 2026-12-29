"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { exigerAdministrateur } from "@/lib/compte";
import type { AAjouter } from "@/lib/ajout";
import { ajouterAppareils, decrireTelephone, saisirImeis, transferer } from "@/lib/stock";

export async function enregistrerFiche(code: string, _: string | null, saisie: FormData) {
  const { client } = await exigerAdministrateur();
  const erreur = await decrireTelephone(client, code, Object.fromEntries(saisie) as Record<string, string>);
  if (erreur) return erreur;
  revalidatePath("/stock");
  return "Enregistré.";
}

export type Ajout = { erreur?: string; ajoutes?: number };

export async function ajouter(point: string, appareils: AAjouter[]): Promise<Ajout> {
  const { client } = await exigerAdministrateur();
  const reponse = await ajouterAppareils(client, point, appareils);
  if (reponse.ajoutes) revalidatePath("/stock");
  return reponse;
}

export async function enregistrerImeis(code: string, _: string | null, saisie: FormData) {
  const { client } = await exigerAdministrateur();
  const erreur = await saisirImeis(client, code, saisie.getAll("imei").map(String));
  if (erreur) return erreur;
  revalidatePath("/stock");
  return "Enregistré.";
}

export async function faireTransfert(_: string | null, formulaire: FormData): Promise<string | null> {
  const { client } = await exigerAdministrateur();
  const champ = (nom: string) => String(formulaire.get(nom) ?? "");
  const resultat = await transferer(client, {
    origine: champ("origine"),
    destination: champ("destination"),
    codes: formulaire.getAll("code").map(String),
    accessoires: formulaire.getAll("accessoire").flatMap((modele) => {
      const quantite = Number(champ(`quantite-${modele}`));
      return Number.isInteger(quantite) && quantite > 0 ? [{ modele: String(modele), quantite }] : [];
    }),
  });
  if ("erreur" in resultat) return resultat.erreur;
  revalidatePath("/", "layout");
  redirect(`/envois/${resultat.envoi}`);
}
