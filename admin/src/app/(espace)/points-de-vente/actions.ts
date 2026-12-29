"use server";

import { revalidatePath } from "next/cache";
import { exigerAdministrateur } from "@/lib/compte";
import { creerPointDeVente, lireSaisie, type Saisie } from "@/lib/points-de-vente";

export type EtatCreation = { erreur?: string; cree?: string; saisie?: Saisie };

export async function creer(_: EtatCreation, formulaire: FormData): Promise<EtatCreation> {
  const { client } = await exigerAdministrateur();
  const saisie = lireSaisie(formulaire);
  const erreur = await creerPointDeVente(client, saisie);
  if (erreur) return { erreur, saisie };
  revalidatePath("/vendeurs", "layout");
  return { cree: saisie.nom };
}
