"use server";

import { revalidatePath } from "next/cache";
import { exigerAdministrateur } from "@/lib/compte";
import { choisirDeviseReference, fixerTaux } from "@/lib/prix";

export type EtatDevise = { erreur?: string; fait?: boolean; valeur?: string };

export async function changerTaux(devise: string, _: EtatDevise, formulaire: FormData): Promise<EtatDevise> {
  const { client } = await exigerAdministrateur();
  const valeur = String(formulaire.get(`taux-${devise}`) ?? "");
  const erreur = await fixerTaux(client, devise, valeur);
  if (erreur) return { erreur, valeur };
  revalidatePath("/devises");
  return { fait: true };
}

export async function changerReference(_: EtatDevise, formulaire: FormData): Promise<EtatDevise> {
  const { client } = await exigerAdministrateur();
  const valeur = String(formulaire.get("reference") ?? "");
  const erreur = await choisirDeviseReference(client, valeur);
  if (erreur) return { erreur, valeur };
  revalidatePath("/devises");
  return { fait: true };
}
