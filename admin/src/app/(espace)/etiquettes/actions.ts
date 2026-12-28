"use server";

import { revalidatePath } from "next/cache";
import { exigerAdministrateur } from "@/lib/compte";
import { preparerEtiquettesLibres } from "@/lib/etiquettes";

export type EtatPlanche = { erreur?: string; nombre?: string };

export async function preparer(_: EtatPlanche, formulaire: FormData): Promise<EtatPlanche> {
  const { client } = await exigerAdministrateur();
  const nombre = String(formulaire.get("nombre") ?? "").trim();
  const erreur = await preparerEtiquettesLibres(client, nombre);
  if (erreur) return { erreur, nombre };
  revalidatePath("/etiquettes");
  return { nombre };
}
