import type { SupabaseClient } from "@supabase/supabase-js";

export type Categorie = { id: string; nom: string; parent: string | null };
export type Suivi = "unite" | "quantite";
export const SUIVIS: { code: Suivi; nom: string; explication: string }[] = [
  { code: "unite", nom: "À l'unité", explication: "Téléphones et tablettes : chaque appareil a son étiquette." },
  { code: "quantite", nom: "Par quantité", explication: "Chargeurs, câbles, coques : seul le nombre compte." },
];
export type Modele = {
  id: string;
  marque: string;
  nom: string;
  categorie: string;
  suivi: Suivi;
  description: string;
  photo: string | null;
  seuil_alerte: number | null;
  codes: string[];
};
export type Saisie = {
  marque: string;
  nom: string;
  categorie: string;
  suivi: string;
  description: string;
  codes: string;
};

const PHOTOS = "modeles";
const PHOTO_MAX = 1_000_000;
const MODELE = "id, marque, nom, categorie, suivi, description, photo, seuil_alerte, codes:code_barres(code)";
const delai = () => AbortSignal.timeout(10_000);

type Ligne = Omit<Modele, "codes"> & { codes: { code: string }[] };
const depuisLigne = (ligne: Ligne): Modele => ({ ...ligne, codes: ligne.codes.map(({ code }) => code).sort() });

export async function lireModeles(serveur: SupabaseClient): Promise<Modele[]> {
  const { data, error } = await serveur
    .from("modele")
    .select(MODELE)
    .is("retire_le", null)
    .order("cree_le")
    .order("nom")
    .abortSignal(delai())
    .overrideTypes<Ligne[], { merge: false }>();
  if (error) throw new Error(`Lecture des modèles : ${error.message}`);
  return data.map(depuisLigne);
}

export async function lireModele(serveur: SupabaseClient, id: string): Promise<Modele | null> {
  const { data, error } = await serveur
    .from("modele")
    .select(MODELE)
    .eq("id", id)
    .is("retire_le", null)
    .abortSignal(delai())
    .maybeSingle()
    .overrideTypes<Ligne, { merge: false }>();
  // 22P02 : l'adresse ne contient pas un identifiant.
  if (error && error.code !== "22P02") throw new Error(`Lecture du modèle : ${error.message}`);
  return data && depuisLigne(data);
}

/** Garde les modèles dont la marque, le nom ou un code-barres contient tous les mots cherchés. */
export function chercher(modeles: Modele[], recherche: string): Modele[] {
  const simple = (texte: string) => texte.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();
  const mots = simple(recherche).split(/\s+/).filter(Boolean);
  return modeles.filter(({ marque, nom, codes }) => {
    const texte = simple([marque, nom, ...codes].join(" "));
    return mots.every((mot) => texte.includes(mot));
  });
}

export async function lireCategories(serveur: SupabaseClient): Promise<Categorie[]> {
  const { data, error } = await serveur
    .from("categorie")
    .select("id, nom, parent")
    .is("retire_le", null)
    .order("nom")
    .abortSignal(delai());
  if (error) throw new Error(`Lecture des catégories : ${error.message}`);
  return data;
}

/** La catégorie principale d'une catégorie, et la sous-catégorie s'il y en a une. */
export function situerCategorie(categories: Categorie[], id: string) {
  const choisie = categories.find((categorie) => categorie.id === id);
  const principale = choisie?.parent ? categories.find((categorie) => categorie.id === choisie.parent) : choisie;
  return { principale, sous: choisie?.parent ? choisie : undefined };
}

/** Les filtres de la liste du catalogue. Une catégorie principale comprend ses sous-catégories. */
export function filtrer(
  modeles: Modele[],
  categories: Categorie[],
  { categorie, suivi, sansPrix, prix }: { categorie?: string; suivi?: string; sansPrix?: boolean; prix: Set<string> },
) {
  return modeles.filter((modele) => {
    const { principale } = situerCategorie(categories, modele.categorie);
    return (
      (!categorie || modele.categorie === categorie || principale?.id === categorie) &&
      (!suivi || modele.suivi === suivi) &&
      (!sansPrix || !prix.has(modele.id))
    );
  });
}

/** Chaque catégorie principale suivie de ses sous-catégories, avec un libellé complet. */
export function rangerCategories(categories: Categorie[]) {
  return categories
    .filter(({ parent }) => !parent)
    .flatMap((principale) => [
      { ...principale, libelle: principale.nom },
      ...categories
        .filter(({ parent }) => parent === principale.id)
        .map((sous) => ({ ...sous, libelle: `${principale.nom} / ${sous.nom}` })),
    ]);
}

/** Rend un message à afficher, ou null si la catégorie est créée. */
export async function creerCategorie(serveur: SupabaseClient, nom: string, parent: string): Promise<string | null> {
  if (!nom || nom.length > 80) return "Donnez un nom de 80 caractères au plus.";
  const { error } = await serveur
    .from("categorie")
    .insert({ nom, parent: parent || null })
    .abortSignal(delai());
  if (!error) return null;
  if (error.code === "23505") return `La catégorie « ${nom} » existe déjà à cet endroit.`;
  return "La catégorie n'a pas pu être enregistrée. Réessayez.";
}

export function lireSaisie(formulaire: FormData): Saisie {
  const champ = (nom: keyof Saisie) => String(formulaire.get(nom) ?? "").trim();
  return {
    marque: champ("marque"),
    nom: champ("nom"),
    categorie: champ("categorie"),
    suivi: champ("suivi"),
    description: champ("description"),
    codes: champ("codes"),
  };
}

/** Rend un message à afficher, ou null si le modèle est enregistré. Sans `id`, il est créé. */
export async function enregistrerModele(
  serveur: SupabaseClient,
  id: string | null,
  saisie: Saisie,
  photo: Blob | null,
): Promise<string | null> {
  const { marque, nom, categorie, suivi, description } = saisie;
  const codes = [...new Set(saisie.codes.split(/[\s,;]+/).filter(Boolean))];
  if (!marque || !nom || !categorie) return "Remplissez la marque, le nom et la catégorie.";
  if (!SUIVIS.some(({ code }) => code === suivi)) return "Choisissez le type de suivi.";
  if (marque.length > 80 || nom.length > 120) return "La marque fait 80 caractères au plus, le nom 120.";
  if (description.length > 500) return "La description fait 500 caractères au plus.";
  const refuse = codes.find((code) => !/^[A-Za-z0-9._/+-]{4,48}$/.test(code));
  if (refuse) return `Le code-barres « ${refuse} » n'est pas valide : 4 à 48 chiffres ou lettres.`;

  const fichier = photo && crypto.randomUUID();
  if (photo && fichier) {
    if (photo.size > PHOTO_MAX || !(await estJpeg(photo))) return "Cette photo ne peut pas être lue. Choisissez-en une autre.";
    const depot = await serveur.storage.from(PHOTOS).upload(fichier, photo, { contentType: "image/jpeg" });
    if (depot.error) return "La photo n'a pas pu être envoyée. Réessayez.";
  }
  const ancienne = id && fichier ? (await lireModele(serveur, id))?.photo : null;

  const { error } = await serveur
    .rpc("enregistrer_modele", { modele: id, marque, nom, categorie, suivi, description, photo: fichier, codes })
    .abortSignal(delai());
  // La base refuse d'effacer une photo encore utilisée par un modèle.
  const inutile = error ? fichier : ancienne;
  if (inutile) await serveur.storage.from(PHOTOS).remove([inutile]);
  if (!error) return null;
  if (error.code === "P0001") return error.message;
  if (error.code === "23505") {
    const code = /^Key \(code\)=\((.+)\) already exists/.exec(error.details ?? "")?.[1];
    return code
      ? `Le code-barres ${code} est déjà celui d'un autre modèle.`
      : `Le modèle « ${marque} ${nom} » existe déjà.`;
  }
  return "Le modèle n'a pas pu être enregistré. Réessayez.";
}

async function estJpeg(photo: Blob) {
  const [a, b, c] = new Uint8Array(await photo.slice(0, 3).arrayBuffer());
  return a === 0xff && b === 0xd8 && c === 0xff;
}

export async function lirePhoto(serveur: SupabaseClient, fichier: string, depot = PHOTOS): Promise<Blob | null> {
  const { data } = await serveur.storage.from(depot).download(fichier);
  return data;
}
