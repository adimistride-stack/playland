"use server";

import { revalidatePath } from "next/cache";
import { traiterRetour } from "@/lib/cas";
import { exigerAdministrateur } from "@/lib/compte";
import type { EtatChoix } from "../choix";

export async function repondre(retour: string, _: EtatChoix, formulaire: FormData): Promise<EtatChoix> {
  const { client } = await exigerAdministrateur();
  const erreur = await traiterRetour(client, retour, String(formulaire.get("choix")));
  revalidatePath("/", "layout");
  return erreur ? { erreur } : {};
}
