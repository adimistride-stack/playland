import type { SupabaseClient } from "@supabase/supabase-js";

export const PAIEMENTS = {
  especes: "Espèces",
  orange_money: "Orange Money",
  mtn_momo: "MTN MoMo",
  wave: "Wave",
  autre: "Autre",
};

export type LigneVente = {
  id: string;
  quantite: number;
  prix: number;
  prix_catalogue: number | null;
  /** Renseigné quand le vendeur a négocié. */
  prix_affiche: number | null;
  motif_prix: string | null;
  decision: "confirme" | "conteste" | null;
  reponse: string | null;
  modele: { marque: string; nom: string; description: string; photo: string | null };
  unite: { code: string } | null;
  /** Le client a rapporté l'article (F32). */
  retour?: { id: string } | null;
  /** Vide tant qu'un taux de change manque. */
  cout: { cout: number; benefice: number; devise: string } | null;
};
type Entete = { devise: string; vendue_le: string; point: { nom: string }; vendeur: { nom: string } };
export type Vente = Entete & {
  id: string;
  numero: number;
  paiement: keyof typeof PAIEMENTS | null;
  annulee_le: string | null;
  motif_annulation: string | null;
  lignes: LigneVente[];
};
export type PrixAConfirmer = Omit<LigneVente, "prix_catalogue" | "decision" | "reponse" | "cout" | "retour"> & {
  prix_affiche: number;
  vente: Entete & { id: string; numero: number };
};

type Article = { code?: string; prix?: unknown; quantite?: unknown };
/** Un téléphone de la vente refusée qu'une autre vente détient déjà. */
export type Conflit = {
  code: string;
  modele: string;
  vendeur: string;
  vendue_le: string;
  remplacants: string[];
  /** La vente retenue : son numéro et le prix payé pour ce téléphone. */
  numero: number;
  montant: number;
};
type Refusee = {
  id: string;
  numero: number | null;
  point_id: string | null;
  faite_le: string;
  refus: string;
  vendeur: string;
  devise: string | null;
  articles: Article[];
  conflits: Conflit[];
};
export type VenteRefusee = Omit<Refusee, "articles"> & { montant: number };
export type Choix = "classer" | "remplacer" | "retenir";

export const VENTES_MAX = 100;
const delai = () => AbortSignal.timeout(10_000);

// `vente` désigne deux fois `profil` : la clé précise laquelle.
const ENTETE = "devise, vendue_le, point:point_de_vente(nom), vendeur:profil!vente_vendeur_fkey(nom)";
const ARTICLE = "id, quantite, prix, prix_affiche, motif_prix, modele(marque, nom, description, photo), unite(code)";

const COLONNES =
  `id, numero, paiement, annulee_le, motif_annulation, ${ENTETE}, ` +
  `lignes:ligne_vente(${ARTICLE}, prix_catalogue, decision, reponse, retour(id), cout:cout_vente(cout, benefice, devise))`;

/** Où en est une vente, et la teinte qui le montre. */
export function etatDe({ annulee_le, lignes }: Vente) {
  if (annulee_le) return ["Annulée", "rouge"] as const;
  const negociees = lignes.filter((ligne) => ligne.prix_affiche !== null);
  if (negociees.some((ligne) => ligne.decision === null)) return ["Prix à confirmer", "orange"] as const;
  if (negociees.some((ligne) => ligne.decision === "conteste")) return ["Prix contesté", "rouge"] as const;
  return ["Validée", "vert"] as const;
}

/** Null si cette vente n'existe pas. */
export async function lireVente(serveur: SupabaseClient, id: string): Promise<Vente | null> {
  // Un identifiant mal formé ferait échouer la requête au lieu de ne rien trouver.
  if (!/^[0-9a-f-]{36}$/i.test(id)) return null;
  const { data, error } = await serveur
    .from("vente")
    .select(COLONNES)
    .eq("id", id)
    .abortSignal(delai())
    .overrideTypes<Vente[], { merge: false }>();
  if (error) throw new Error(`Lecture de la vente : ${error.message}`);
  return data[0] ?? null;
}

/** Les dernières ventes, la plus récente d'abord, annulées comprises. */
export async function lireVentes(serveur: SupabaseClient, point: string | null = null): Promise<Vente[]> {
  const requete = serveur.from("vente").select(COLONNES);
  const { data, error } = await (point ? requete.eq("point_de_vente", point) : requete)
    .order("vendue_le", { ascending: false })
    .order("id")
    .limit(VENTES_MAX)
    .abortSignal(delai())
    .overrideTypes<Vente[], { merge: false }>();
  if (error) throw new Error(`Lecture des ventes : ${error.message}`);
  return data;
}

/** Les prix négociés qui attendent une réponse, quel que soit leur âge. */
export async function lirePrixAConfirmer(
  serveur: SupabaseClient,
  point: string | null = null,
): Promise<PrixAConfirmer[]> {
  const requete = serveur
    .from("ligne_vente")
    .select(`${ARTICLE}, vente!inner(id, numero, ${ENTETE}, annulee_le)`)
    .not("prix_affiche", "is", null)
    .is("decision", null)
    .is("vente.annulee_le", null);
  const { data, error } = await (point ? requete.eq("vente.point_de_vente", point) : requete)
    .order("id")
    .limit(VENTES_MAX)
    .abortSignal(delai())
    .overrideTypes<PrixAConfirmer[], { merge: false }>();
  if (error) throw new Error(`Lecture des prix à confirmer : ${error.message}`);
  return data.sort((a, b) => b.vente.vendue_le.localeCompare(a.vente.vendue_le));
}

/** Une vente faite sans Internet puis refusée : l'argent a pu être encaissé. */
export async function lireVentesRefusees(serveur: SupabaseClient): Promise<VenteRefusee[]> {
  const { data, error } = await serveur.rpc("ventes_refusees").abortSignal(delai());
  if (error) throw new Error(`Lecture des ventes refusées : ${error.message}`);
  return (data as Refusee[]).map(({ articles, ...vente }) => ({
    ...vente,
    montant: articles.reduce((total, { prix, quantite }) => total + (Number(prix) || 0) * (Number(quantite ?? 1) || 0), 0),
  }));
}

export async function lireDelaiAnnulation(serveur: SupabaseClient): Promise<number> {
  const { data, error } = await serveur.from("reglage").select("delai_annulation").abortSignal(delai()).single();
  if (error) throw new Error(`Lecture du délai d'annulation : ${error.message}`);
  return data.delai_annulation;
}

/** Les motifs de la base sont déjà écrits pour l'utilisateur. */
const message = (error: { code?: string; message: string } | null) =>
  error && (error.code === "P0001" ? error.message : "L'enregistrement a échoué. Réessayez.");

/** Rend un message à afficher, ou null si la réponse est enregistrée. */
export async function repondrePrix(serveur: SupabaseClient, ligne: string, accepte: boolean, reponse: string) {
  const { error } = await serveur.rpc("repondre_prix", { ligne, accepte, reponse }).abortSignal(delai());
  return message(error);
}

export async function traiterVenteRefusee(
  serveur: SupabaseClient,
  operation: string,
  choix: Choix,
  { ancien, nouveau, motif }: { ancien?: string; nouveau?: string; motif?: string } = {},
) {
  const { error } = await serveur
    .rpc("traiter_vente_refusee", { operation, choix, ancien, nouveau, motif })
    .abortSignal(delai());
  return message(error);
}

export async function choisirDelaiAnnulation(serveur: SupabaseClient, saisie: string) {
  const minutes = saisie.trim();
  if (!/^\d{1,4}$/.test(minutes) || Number(minutes) > 1440) return "Donnez un nombre de minutes, de 0 à 1440.";
  const { error } = await serveur.rpc("choisir_delai_annulation", { minutes: Number(minutes) }).abortSignal(delai());
  return message(error);
}
