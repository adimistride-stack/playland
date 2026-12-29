"use server";

import { revalidatePath } from "next/cache";
import { exigerAdministrateur } from "@/lib/compte";
import { choisirDestinataire, fixerTauxAu } from "@/lib/parametres";
import { choisirDeviseReference } from "@/lib/prix";
import { choisirDelaiAnnulation } from "@/lib/ventes";

export type Etat = { erreur?: string; fait?: boolean };

/** « Mettre à jour » n'enregistre que les devises ; « Enregistrer », toute la page. */
export async function enregistrer(_: Etat, formulaire: FormData): Promise<Etat> {
  const { client } = await exigerAdministrateur();
  const champ = (nom: string) => String(formulaire.get(nom) ?? "");
  const tout = champ("bloc") !== "devises";
  const erreur =
    (await choisirDeviseReference(client, champ("reference"))) ??
    (champ("taux") ? await fixerTauxAu(client, champ("locale"), champ("taux"), champ("effet")) : null) ??
    (tout ? await choisirDelaiAnnulation(client, champ("delai")) : null) ??
    (tout ? await choisirDestinataire(client, champ("destinataire")) : null);
  revalidatePath("/parametres");
  return erreur ? { erreur } : { fait: true };
}
