"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import {
  choisirEtiquetage,
  corrigerCouts,
  declarerManquant,
  enregistrerEnvoi,
  fairePartir,
  lireSaisie,
  retirerDuDepart,
  rouvrirReception,
  scannerDepart,
  traiterSignalement,
  type Scan,
} from "@/lib/envois";

export type EtatEnvoi = { erreur?: string; fait?: boolean };

/** Le brouillon, avec le choix d'étiquetage ; `intention` fait aussi partir l'envoi. */
export async function enregistrer(id: string | null, _: EtatEnvoi, formulaire: FormData): Promise<EtatEnvoi> {
  const { client } = await exigerAdministrateur();
  const resultat = await enregistrerEnvoi(client, id, lireSaisie(formulaire), await lireDevises(client));
  if ("erreur" in resultat) return resultat;
  const etiquetage = formulaire.get("etiquetage") === "reception" ? "reception" : "depart";
  const partir = formulaire.get("intention") === "valider";
  const erreur =
    (await choisirEtiquetage(client, resultat.id, etiquetage)) ??
    (partir ? await fairePartir(client, resultat.id) : null);
  revalidatePath("/", "layout");
  // Un nouvel envoi est enregistré même si la suite est refusée : on l'ouvre pour reprendre là.
  if (!id) redirect(`/envois/${resultat.id}${erreur ? "?reprendre=1" : ""}`);
  return erreur ? { erreur } : { fait: true };
}

export async function corriger(id: string, _: EtatEnvoi, formulaire: FormData): Promise<EtatEnvoi> {
  const { client } = await exigerAdministrateur();
  const erreur = await corrigerCouts(client, id, lireSaisie(formulaire), await lireDevises(client));
  if (erreur) return { erreur };
  revalidatePath("/envois", "layout");
  return { fait: true };
}

export async function scanner(id: string, code: string, modele: string): Promise<Scan> {
  const { client } = await exigerAdministrateur();
  const scan = await scannerDepart(client, id, code, modele);
  if (!("erreur" in scan)) revalidatePath(`/envois/${id}`);
  return scan;
}

export async function retirer(id: string, code: string): Promise<string | null> {
  const { client } = await exigerAdministrateur();
  const erreur = await retirerDuDepart(client, id, code);
  revalidatePath(`/envois/${id}`);
  return erreur;
}

export async function rouvrir(id: string): Promise<string | null> {
  const { client } = await exigerAdministrateur();
  const erreur = await rouvrirReception(client, id);
  revalidatePath("/", "layout");
  return erreur;
}

export async function declarer(id: string, code: string, perdu: boolean): Promise<string | null> {
  const { client } = await exigerAdministrateur();
  const erreur = await declarerManquant(client, id, code, perdu);
  revalidatePath("/", "layout");
  return erreur;
}

export async function reconnaitre(signalement: string, formulaire: FormData): Promise<string | null> {
  const { client } = await exigerAdministrateur();
  const champ = (nom: string) => String(formulaire.get(nom) ?? "").trim();
  const reconnu = { modele: champ("modele"), quantite: champ("quantite"), prix: champ("prix"), devise: champ("devise") };
  const erreur = await traiterSignalement(client, signalement, reconnu, await lireDevises(client));
  if (!erreur) revalidatePath("/", "layout");
  return erreur;
}

export async function classer(signalement: string): Promise<string | null> {
  const { client } = await exigerAdministrateur();
  const erreur = await traiterSignalement(client, signalement, null, []);
  if (!erreur) revalidatePath("/", "layout");
  return erreur;
}
