"use server";

import { revalidatePath } from "next/cache";
import { exigerAdministrateur } from "@/lib/compte";
import { supprimer, type Quoi } from "@/lib/suppression";

export async function supprimerElement(quoi: Quoi, id: string): Promise<string | null> {
  const { client } = await exigerAdministrateur();
  const erreur = await supprimer(client, quoi, id);
  revalidatePath("/", "layout");
  return erreur;
}
