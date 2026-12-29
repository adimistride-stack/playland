"use server";

import { revalidatePath } from "next/cache";
import { deciderEcart } from "@/lib/cas";
import { exigerAdministrateur } from "@/lib/compte";
import type { EtatChoix } from "../choix";

export async function repondre(ligne: string, _: EtatChoix, formulaire: FormData): Promise<EtatChoix> {
  const { client } = await exigerAdministrateur();
  const erreur = await deciderEcart(client, ligne, String(formulaire.get("choix")));
  revalidatePath("/", "layout");
  return erreur ? { erreur } : {};
}
