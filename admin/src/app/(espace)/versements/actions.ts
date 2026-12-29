"use server";

import { revalidatePath } from "next/cache";
import { exigerAdministrateur } from "@/lib/compte";
import { traiterVersement } from "@/lib/versements";

export type EtatVersement = { erreur?: string; motif?: string };

export async function repondre(versement: string, _: EtatVersement, formulaire: FormData): Promise<EtatVersement> {
  const { client } = await exigerAdministrateur();
  const motif = String(formulaire.get("motif") ?? "");
  const erreur = await traiterVersement(client, versement, formulaire.get("choix") === "confirmer", motif);
  revalidatePath("/", "layout");
  return erreur ? { erreur, motif } : {};
}
