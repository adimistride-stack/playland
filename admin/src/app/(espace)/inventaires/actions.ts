"use server";

import { revalidatePath } from "next/cache";
import { corrigerEcart, demanderRecomptage } from "@/lib/cas";
import { exigerAdministrateur } from "@/lib/compte";

export type EtatEcart = { erreur?: string; choix?: string; commentaire?: string };

export async function decider(
  inventaire: string,
  ligne: string,
  _: EtatEcart,
  formulaire: FormData,
): Promise<EtatEcart> {
  const { client } = await exigerAdministrateur();
  const choix = String(formulaire.get("choix") ?? "");
  const commentaire = String(formulaire.get("commentaire") ?? "");
  const erreur =
    formulaire.get("geste") === "recompter"
      ? await demanderRecomptage(client, inventaire)
      : await corrigerEcart(client, ligne, choix, commentaire);
  revalidatePath("/", "layout");
  return erreur ? { erreur, choix, commentaire } : {};
}
