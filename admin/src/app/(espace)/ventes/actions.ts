"use server";

import { revalidatePath } from "next/cache";
import { exigerAdministrateur } from "@/lib/compte";
import { choisirDelaiAnnulation, repondrePrix, traiterVenteRefusee, type Choix } from "@/lib/ventes";

export type EtatVente = { erreur?: string; fait?: boolean; valeur?: string };

const champ = (formulaire: FormData, nom: string) => String(formulaire.get(nom) ?? "");

/** La page change même après un refus : un autre onglet a pu passer avant. */
function rendre(erreur: string | null, valeur?: string): EtatVente {
  revalidatePath("/", "layout");
  return erreur ? { erreur, valeur } : { fait: true };
}

export async function repondre(ligne: string, _: EtatVente, formulaire: FormData): Promise<EtatVente> {
  const { client } = await exigerAdministrateur();
  const reponse = champ(formulaire, "reponse");
  const accepte = champ(formulaire, "choix") === "confirmer";
  return rendre(await repondrePrix(client, ligne, accepte, reponse), reponse);
}

export async function traiter(
  vente: string,
  choix: Choix,
  ancien: string | null,
  _: EtatVente,
  formulaire: FormData,
): Promise<EtatVente> {
  const { client } = await exigerAdministrateur();
  const motif = champ(formulaire, "motif");
  const nouveau = champ(formulaire, "nouveau");
  return rendre(await traiterVenteRefusee(client, vente, choix, { ancien: ancien ?? undefined, nouveau, motif }), motif);
}

export async function changerDelai(_: EtatVente, formulaire: FormData): Promise<EtatVente> {
  const { client } = await exigerAdministrateur();
  const saisie = champ(formulaire, "delai");
  const erreur = await choisirDelaiAnnulation(client, saisie);
  if (erreur) return { erreur, valeur: saisie };
  revalidatePath("/ventes");
  return { fait: true };
}
