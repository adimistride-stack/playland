import type { SupabaseClient } from "@supabase/supabase-js";

/** F32, F33, F34, F39, F41 : les retours, les défectueux, les inventaires et les pertes. */
export type Retour = {
  id: string;
  numero: number;
  le: string;
  photo: string | null;
  vente: string;
  vente_numero: number;
  /** Vide quand le vendeur n'a rien ajouté au motif. */
  commentaire: string;
  /** Une photo est jointe au retour. */
  avec_photo?: boolean;
  code: string;
  nom: string;
  point: string;
  vendeur: string;
  motif: string;
  montant: number;
  prix: number;
  devise: string;
  /** Remboursé avec l'argent des ventes. */
  par_vendeur: boolean;
  decision: "stock" | "defectueux" | null;
};
export type Defaut = {
  id: string;
  le: string;
  code: string | null;
  nom: string;
  quantite: number;
  point: string;
  vendeur: string;
  commentaire: string;
};

type Modele = { nom: string; description: string; photo: string | null };

export type Ecart = {
  id: string;
  /** Null pour un code que le serveur ne connaît pas. */
  modele: string | null;
  nom: string | null;
  description: string | null;
  photo: string | null;
  code: string | null;
  commentaire: string | null;
  /** Dans la devise de référence ; null pour un surplus, ou tant qu'un taux manque. */
  cout: number | null;
  attendu: number;
  compte: number;
  statut: string | null;
  decision: keyof typeof DECISIONS | null;
};
export type Inventaire = {
  id: string;
  numero: number;
  le: string;
  point: string;
  vendeur: string;
  attendus: number;
  comptes: number;
  recomptage_le: string | null;
  devise: string;
  lignes: Ecart[];
  modeles: (Modele & { id: string; attendu: number; compte: number })[];
};

export const DECISIONS = {
  perte: "Compté en perte",
  vol: "Compté en vol",
  erreur: "Erreur de comptage, stock inchangé",
  corrige: "Stock corrigé",
  remplace: "Remplacé par un inventaire plus récent",
};

/** « 1 article », « -1 article », « 85 articles ». */
export const articles = (nombre: number) => `${nombre} article${Math.abs(nombre) > 1 ? "s" : ""}`;

/** Où en est un inventaire, et la teinte qui le montre. */
export function etatInventaire({ lignes, recomptage_le }: Inventaire) {
  if (!lignes.some(({ decision }) => !decision)) {
    return [lignes.length === 0 ? "Aucun écart" : "Traité", "vert"] as const;
  }
  return [recomptage_le ? "Recomptage demandé" : "Écart à valider", "orange"] as const;
}

/** Ce que la validation va changer, dit avant de valider. */
export function effet({ attendu, compte, nom, code, cout }: Ecart, choix: string, montant: (cout: number) => string) {
  if (choix === "erreur") return "Après validation, le stock reste inchangé.";
  const ecart = Math.abs(attendu - compte);
  if (choix === "corrige") {
    return code === null
      ? `Après validation, le stock passera à ${compte} pour ${nom}.`
      : `Après validation, le téléphone ${code} revient en stock.`;
  }
  const stock =
    code === null
      ? `Après validation, le stock passera à ${compte} pour ${nom}.`
      : `Après validation, le téléphone ${code} sort du stock.`;
  const nature = choix === "vol" ? "Un vol" : "Une perte";
  const inscrit = choix === "vol" ? "inscrit" : "inscrite";
  return cout === null
    ? `${stock} ${nature} de ${articles(ecart)} sera ${inscrit} dans le rapport.`
    : `${stock} ${nature} de ${montant(cout)} sera ${inscrit} dans le rapport.`;
}

export const NATURES = { defectueux: "Défectueux", perdu: "Perdu", vol: "Volé" };

export type Pertes = {
  devise: string;
  pertes: {
    le: string;
    nature: keyof typeof NATURES;
    point: string;
    nom: string;
    code: string | null;
    quantite: number;
    /** Null tant qu'un coût ou un taux manque. */
    cout: number | null;
  }[];
  a_perte: { le: string; point: string; nom: string; code: string | null; quantite: number; perte: number | null }[];
  benefice: number;
  stock: {
    point: string;
    nom: string;
    pieces: number;
    cout: number;
    vente: number;
    potentiel: number;
    inconnus: number;
  }[];
};

/** Les choix d'un écart, selon qu'il manque quelque chose ou qu'il y a du surplus. */
export function choixEcart({ attendu, compte, code, statut }: Ecart) {
  const erreur = { code: "erreur", nom: "Erreur de comptage" };
  if (attendu > compte) return [{ code: "perte", nom: "Perte" }, { code: "vol", nom: "Vol" }, erreur];
  // Seul un téléphone déclaré perdu revient en stock ; les quantités suivent toujours le comptage.
  return code === null || statut === "perdu" ? [{ code: "corrige", nom: "Corriger le stock" }, erreur] : [erreur];
}

/** Le coût des pertes connues, et le nombre de pièces dont il manque. */
export function totaliserPertes(pertes: Pertes["pertes"]) {
  return pertes.reduce(
    (total, { cout, quantite }) => ({
      cout: total.cout + (cout ?? 0),
      inconnus: total.inconnus + (cout === null ? quantite : 0),
    }),
    { cout: 0, inconnus: 0 },
  );
}

const delai = () => AbortSignal.timeout(10_000);

async function appeler<T>(serveur: SupabaseClient, fonction: string, parametres?: object): Promise<T> {
  const { data, error } = await serveur.rpc(fonction, parametres).abortSignal(delai());
  if (error) throw new Error(`Lecture ${fonction} : ${error.message}`);
  return data as T;
}

export async function lireRetours(serveur: SupabaseClient, point: string | null = null) {
  // La base dit « photo » par oui ou non ; la page attend l'image du modèle sous ce nom.
  type Lu = Omit<Retour, "photo" | "avec_photo"> & { photo: boolean; image: string | null };
  const { retours, defauts } = await appeler<{ retours: Lu[]; defauts: Defaut[] }>(serveur, "retours", { point });
  return { retours: retours.map(({ image, photo, ...r }) => ({ ...r, photo: image, avec_photo: photo })), defauts };
}
export const lireInventaires = (serveur: SupabaseClient, point: string | null = null) =>
  appeler<Inventaire[]>(serveur, "inventaires", { point });
export const lirePertes = (serveur: SupabaseClient, debut: string, fin: string) =>
  appeler<Pertes>(serveur, "suivre_pertes", { debut, fin });

/** Ce qui attend une décision, pour le tableau de bord. */
export async function compterCas(serveur: SupabaseClient) {
  const compter = async (table: "retour" | "ligne_inventaire") => {
    const { count, error } = await serveur
      .from(table)
      .select("*", { count: "exact", head: true })
      .is("decision", null)
      .abortSignal(delai());
    if (error) throw new Error(`Lecture ${table} : ${error.message}`);
    return count ?? 0;
  };
  const [retours, ecarts] = await Promise.all([compter("retour"), compter("ligne_inventaire")]);
  return { retours, ecarts };
}

async function decider(serveur: SupabaseClient, fonction: string, parametres: object) {
  const { error } = await serveur.rpc(fonction, parametres).abortSignal(delai());
  if (!error) return null;
  // Les motifs de la base sont déjà écrits pour l'utilisateur.
  return error.code === "P0001" ? error.message : "L'enregistrement a échoué. Réessayez.";
}

export const traiterRetour = (serveur: SupabaseClient, retour: string, choix: string) =>
  decider(serveur, "traiter_retour", { retour, choix });
export const corrigerEcart = (serveur: SupabaseClient, ligne: string, choix: string, commentaire: string) =>
  decider(serveur, "corriger_ecart", { ligne, choix, commentaire });
export const demanderRecomptage = (serveur: SupabaseClient, inventaire: string) =>
  decider(serveur, "demander_recomptage", { inventaire });
