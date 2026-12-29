"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { exigerAdministrateur } from "@/lib/compte";
import { lireMontant, type AAjouter } from "@/lib/ajout";
import { enregistrerModele, lireModeles, lireSaisie } from "@/lib/catalogue";
import { lireDevises } from "@/lib/devises";
import { fixerPrix } from "@/lib/prix";
import { ajouterAppareils, decrireTelephone, saisirImeis, transferer } from "@/lib/stock";

export async function enregistrerFiche(code: string, _: string | null, saisie: FormData) {
  const { client } = await exigerAdministrateur();
  const erreur = await decrireTelephone(client, code, Object.fromEntries(saisie) as Record<string, string>);
  if (erreur) return erreur;
  revalidatePath("/stock");
  return "Enregistré.";
}

export type Ajout = { erreur?: string; ajoutes?: number };

export async function ajouter(point: string, appareils: AAjouter[]): Promise<Ajout> {
  const { client } = await exigerAdministrateur();
  const reponse = await ajouterAppareils(client, point, appareils);
  if (reponse.ajoutes) revalidatePath("/stock");
  return reponse;
}

export type Article = {
  marque: string;
  nom: string;
  point: string;
  envoyer: boolean;
  lignes: Partial<AAjouter>[];
  frais: { nature: string; montant: number; devise: string }[];
  /** Sans stock à ajouter, le prix de vente du modèle seul. */
  prix: { montant: string; devise: string };
};

/** Crée le modèle s'il est nouveau, puis met le stock en boutique ou en envoi. */
export async function ajouterArticle(formulaire: FormData): Promise<Ajout & { fait?: boolean }> {
  const { client } = await exigerAdministrateur();
  const article = JSON.parse(String(formulaire.get("article"))) as Article;
  const simple = (marque: string, nom: string) => `${marque.trim()} ${nom.trim()}`.toLowerCase();
  const chercher = async () =>
    (await lireModeles(client)).find((m) => simple(m.marque, m.nom) === simple(article.marque, article.nom));
  let modele = await chercher();
  if (!modele) {
    const photo = formulaire.get("photo");
    const erreur = await enregistrerModele(
      client,
      null,
      lireSaisie(formulaire),
      photo instanceof Blob && photo.size ? photo : null,
    );
    if (erreur) return { erreur };
    modele = await chercher();
    if (!modele) return { erreur: "Le modèle n'a pas pu être créé. Réessayez." };
    revalidatePath("/catalogue");
  }
  if (article.lignes.length === 0) {
    if (lireMontant(article.prix.montant)) {
      const devise = (await lireDevises(client)).find(({ code }) => code === article.prix.devise);
      const erreur = await fixerPrix(client, modele.id, article.prix.montant, devise);
      if (erreur) return { erreur };
    }
    revalidatePath("/", "layout");
    return { fait: true };
  }
  const { marque, nom } = modele;
  const reponse = await ajouterAppareils(
    client,
    article.point,
    article.lignes.map((ligne) => ({ batterie: null, etat: null, remarque: null, ...ligne, marque, nom })),
    article,
  );
  if (reponse.ajoutes) revalidatePath("/", "layout");
  return reponse;
}

export async function enregistrerImeis(code: string, _: string | null, saisie: FormData) {
  const { client } = await exigerAdministrateur();
  const erreur = await saisirImeis(client, code, saisie.getAll("imei").map(String));
  if (erreur) return erreur;
  revalidatePath("/stock");
  return "Enregistré.";
}

export async function faireTransfert(_: string | null, formulaire: FormData): Promise<string | null> {
  const { client } = await exigerAdministrateur();
  const champ = (nom: string) => String(formulaire.get(nom) ?? "");
  const resultat = await transferer(client, {
    origine: champ("origine"),
    destination: champ("destination"),
    codes: formulaire.getAll("code").map(String),
    accessoires: formulaire.getAll("accessoire").flatMap((modele) => {
      const quantite = Number(champ(`quantite-${modele}`));
      return Number.isInteger(quantite) && quantite > 0 ? [{ modele: String(modele), quantite }] : [];
    }),
  });
  if ("erreur" in resultat) return resultat.erreur;
  revalidatePath("/", "layout");
  redirect(`/envois/${resultat.envoi}`);
}
