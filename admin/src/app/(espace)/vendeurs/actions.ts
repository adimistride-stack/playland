"use server";

import { revalidatePath } from "next/cache";
import { serviceDesComptes } from "@/lib/administration";
import { exigerAdministrateur } from "@/lib/compte";
import {
  activerVendeur,
  creerVendeur,
  lireSaisie,
  modifierVendeur,
  reinitialiserMotDePasse,
  type Resultat,
  type Saisie,
} from "@/lib/vendeurs";

export type EtatCreation = { resultat?: Resultat; saisie?: Saisie };

export async function creer(_: EtatCreation, formulaire: FormData): Promise<EtatCreation> {
  const { client } = await exigerAdministrateur();
  const saisie = lireSaisie(formulaire);
  const resultat = await creerVendeur(client, serviceDesComptes(), saisie);
  revalidatePath("/vendeurs");
  return { resultat, saisie };
}

export async function activer(id: string, actif: boolean): Promise<string | null> {
  const { client } = await exigerAdministrateur();
  const erreur = await activerVendeur(client, id, actif);
  revalidatePath("/vendeurs");
  return erreur;
}

export async function reinitialiser(id: string): Promise<Resultat> {
  const { client } = await exigerAdministrateur();
  const resultat = await reinitialiserMotDePasse(client, serviceDesComptes(), id);
  revalidatePath("/vendeurs");
  return resultat;
}

export type EtatModification = { erreur?: string; fait?: boolean };

export async function modifier(id: string, _: EtatModification, formulaire: FormData): Promise<EtatModification> {
  const { client } = await exigerAdministrateur();
  const { nom, email, pointDeVente } = lireSaisie(formulaire);
  const telephone = String(formulaire.get("telephone") ?? "").trim();
  const erreur = await modifierVendeur(client, serviceDesComptes(), id, { nom, email, telephone, pointDeVente });
  revalidatePath("/vendeurs");
  return erreur ? { erreur } : { fait: true };
}
