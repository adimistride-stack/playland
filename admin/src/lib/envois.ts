import type { SupabaseClient } from "@supabase/supabase-js";
import type { Suivi } from "./catalogue";
import type { Devise } from "./devises";
import { lireNombre } from "./prix";

export type Statut = "preparation" | "attendu" | "recu";
export const STATUTS: Record<Statut, string> = {
  preparation: "En préparation",
  attendu: "En attente de réception",
  recu: "Réceptionné",
};
export const FRAIS = [
  { nature: "transport", nom: "Transport" },
  { nature: "douane", nom: "Douane" },
  { nature: "autres", nom: "Autres frais" },
];

type Entete = { id: string; reference: string; date_envoi: string; statut: Statut; point: { nom: string; ville: string } };
export type ResumeEnvoi = Entete & { point_de_vente: string; origine: { nom: string } | null; lignes: { quantite: number }[] };
export type LigneEnvoi = {
  quantite: number;
  recue: number;
  modele: { id: string; marque: string; nom: string; suivi: Suivi; description: string; photo: string | null };
  cout: { prix_achat: number; devise: string } | null;
};
export type Frais = { nature: string; montant: number; devise: string };
export type Envoi = Entete & {
  point_de_vente: string;
  parti_le: string | null;
  etiquetage: "depart" | "reception";
  origine: { nom: string } | null;
  lignes: LigneEnvoi[];
  frais: Frais[];
};
export type Cout = { modele: string; valeur: number | null; frais: number | null; cout_unitaire: number | null };
/** `recue_le` est vide tant que le téléphone n'est pas arrivé. */
export type Unite = { code: string; modele: string; statut: string; au_depart: boolean; recue_le: string | null };
export type Signalement = {
  id: string;
  code: string;
  commentaire: string;
  cree_le: string;
  traite_le: string | null;
  auteur: { nom: string };
  modele: { marque: string; nom: string } | null;
};
export type ATraiter = { id: string; reference: string; manquants: number; signalements: number };
export type Alerte = { id: string; faite_le: string; refus: string | null; auteur: { nom: string } };

export type LigneSaisie = { modele: string; quantite: string; prix: string; devise: string };
export type FraisSaisis = { nature: string; montant: string; devise: string };
export type Saisie = { reference: string; point: string; date: string; lignes: LigneSaisie[]; frais: FraisSaisis[] };

const PANNE = "L'envoi n'a pas pu être enregistré. Réessayez.";
const PAGE = 1000;
const delai = () => AbortSignal.timeout(10_000);
/** P0001 : un refus de la base, écrit pour être affiché. */
const motif = (error: { code: string; message: string }, defaut: string) =>
  error.code === "P0001" ? error.message : defaut;

/** Le serveur rend au plus 1000 lignes à la fois. */
export async function lireTout<T>(
  lire: (de: number, a: number) => PromiseLike<{ data: T[] | null; error: { message: string } | null }>,
): Promise<T[]> {
  const tout: T[] = [];
  for (;;) {
    const { data, error } = await lire(tout.length, tout.length + PAGE - 1);
    if (error) throw new Error(`Lecture d'une liste : ${error.message}`);
    tout.push(...(data ?? []));
    if (!data || data.length < PAGE) return tout;
  }
}

export async function lireEnvois(serveur: SupabaseClient): Promise<ResumeEnvoi[]> {
  return lireTout((de, a) =>
    serveur
      .from("envoi")
      .select(
        "id, reference, date_envoi, statut, point_de_vente, point:point_de_vente!envoi_point_de_vente_fkey(nom, ville), " +
          "origine:point_de_vente!envoi_origine_fkey(nom), lignes:ligne_envoi(quantite)",
      )
      .order("date_envoi", { ascending: false })
      .order("id")
      .range(de, a)
      .abortSignal(delai())
      .overrideTypes<ResumeEnvoi[], { merge: false }>(),
  );
}

export async function lireEnvoi(serveur: SupabaseClient, id: string): Promise<Envoi | null> {
  const { data, error } = await serveur
    .from("envoi")
    .select(
      "id, reference, date_envoi, statut, parti_le, etiquetage, point_de_vente, " +
        "point:point_de_vente!envoi_point_de_vente_fkey(nom, ville), origine:point_de_vente!envoi_origine_fkey(nom), " +
        "lignes:ligne_envoi(quantite, recue, modele(id, marque, nom, suivi, description, photo), cout:cout_ligne(prix_achat, devise)), " +
        "frais:cout_frais(nature, montant, devise)",
    )
    .eq("id", id)
    .abortSignal(delai())
    .maybeSingle()
    .overrideTypes<Envoi, { merge: false }>();
  // 22P02 : l'adresse ne contient pas un identifiant.
  if (error && error.code !== "22P02") throw new Error(`Lecture de l'envoi : ${error.message}`);
  if (!data) return null;
  return { ...data, lignes: data.lignes.toSorted((a, b) => nomDuModele(a.modele).localeCompare(nomDuModele(b.modele))) };
}

/** La marque reste sur la fiche : les listes montrent le nom seul. */
export const nomDuModele = ({ nom }: { nom: string; marque?: string }) => nom;

/** Les montants sont dans la devise de référence, vides si un taux manque. */
export async function lireCouts(serveur: SupabaseClient, envoi: string): Promise<Cout[]> {
  const { data, error } = await serveur.rpc("couts_envoi", { envoi }).abortSignal(delai());
  if (error) throw new Error(`Calcul des coûts : ${error.message}`);
  return data;
}

/** Les téléphones scannés au départ ou à la réception, le dernier d'abord. */
export async function lireUnites(serveur: SupabaseClient, envoi: string): Promise<Unite[]> {
  return lireTout((de, a) =>
    serveur
      .from("unite")
      .select("code, modele, statut, au_depart, recue_le")
      .eq("envoi", envoi)
      .order("statut_le", { ascending: false })
      .order("code")
      .range(de, a)
      .abortSignal(delai())
      .overrideTypes<Unite[], { merge: false }>(),
  );
}

/** Ce que la réception a de suspect : opérations refusées, ou téléphone dont l'heure est fausse. */
export async function lireAlertes(serveur: SupabaseClient, envoi: string): Promise<Alerte[]> {
  return lireTout((de, a) =>
    serveur
      .from("operation")
      .select("id, faite_le, refus, auteur:profil!operation_auteur_fkey(nom)")
      .eq("contenu->>envoi", envoi)
      .or("refus.not.is.null,horloge_decalee.is.true")
      .order("recue_le", { ascending: false })
      .order("id")
      .range(de, a)
      .abortSignal(delai())
      .overrideTypes<Alerte[], { merge: false }>(),
  );
}

/** Les produits inconnus de cet envoi, ceux à traiter d'abord. */
export async function lireSignalements(serveur: SupabaseClient, envoi: string): Promise<Signalement[]> {
  const { data, error } = await serveur
    .from("signalement")
    .select("id, code, commentaire, cree_le, traite_le, auteur:profil(nom), modele(marque, nom)")
    .eq("envoi", envoi)
    .order("traite_le", { nullsFirst: true })
    .order("cree_le")
    .abortSignal(delai())
    .overrideTypes<Signalement[], { merge: false }>();
  if (error) throw new Error(`Lecture des signalements : ${error.message}`);
  return data;
}

type EnvoiVise = { envoi: { id: string; reference: string } };

/** Les envois où une décision est attendue : téléphone manquant après clôture, ou produit signalé. */
export async function lireATraiter(serveur: SupabaseClient): Promise<ATraiter[]> {
  const [manquants, signalements] = await Promise.all([
    lireTout((de, a) =>
      serveur
        .from("unite")
        .select("envoi!unite_envoi_fkey!inner(id, reference)")
        .eq("statut", "en_transit")
        .eq("envoi.statut", "recu")
        .order("id")
        .range(de, a)
        .abortSignal(delai())
        .overrideTypes<EnvoiVise[], { merge: false }>(),
    ),
    lireTout((de, a) =>
      serveur
        .from("signalement")
        .select("envoi(id, reference)")
        .is("traite_le", null)
        .order("id")
        .range(de, a)
        .abortSignal(delai())
        .overrideTypes<EnvoiVise[], { merge: false }>(),
    ),
  ]);
  const parEnvoi = new Map<string, ATraiter>();
  const compter = (vises: EnvoiVise[], champ: "manquants" | "signalements") => {
    for (const { envoi } of vises) {
      const connu = parEnvoi.get(envoi.id) ?? { ...envoi, manquants: 0, signalements: 0 };
      parEnvoi.set(envoi.id, { ...connu, [champ]: connu[champ] + 1 });
    }
  };
  compter(manquants, "manquants");
  compter(signalements, "signalements");
  return [...parEnvoi.values()].toSorted((a, b) => a.reference.localeCompare(b.reference));
}

export function ecrireJour(jour: string): string {
  return new Intl.DateTimeFormat("fr-FR", { dateStyle: "medium", timeZone: "UTC" }).format(new Date(jour));
}

/** La date du jour pour l'administrateur, au format des champs de date. */
export function aujourdhui(maintenant = new Date()): string {
  return new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Paris" }).format(maintenant);
}

export function lireSaisie(formulaire: FormData): Saisie {
  const champ = (nom: string) => String(formulaire.get(nom) ?? "").trim();
  const colonne = (nom: string) => formulaire.getAll(nom).map((valeur) => String(valeur).trim());
  const sansSymbole = (montant: string) => montant.replace(/[€$¥]|FCFA/g, "").trim();
  const [quantites, prix, devises] = ["quantite", "prix", "devise"].map(colonne);
  return {
    reference: champ("reference"),
    point: champ("point"),
    date: champ("date"),
    lignes: colonne("modele").map((modele, rang) => ({
      modele,
      quantite: quantites[rang] ?? "",
      prix: sansSymbole(prix[rang] ?? ""),
      devise: devises[rang] ?? "",
    })),
    frais: FRAIS.map(({ nature }) => ({ nature, montant: sansSymbole(champ(nature)), devise: champ(`devise-${nature}`) })),
  };
}

type Couts = {
  lignes: { modele: string; prix: string; devise: string }[];
  frais: { nature: string; montant: string; devise: string }[];
};

/** Rend un message à afficher, ou les coûts prêts pour la base. Un frais vide n'est pas enregistré. */
function preparerCouts({ lignes, frais }: Saisie, devises: Devise[]): string | Couts {
  const montant = (saisie: string, code: string) => {
    const devise = devises.find((connue) => connue.code === code);
    return devise ? lireNombre(saisie, devise.decimales) : null;
  };
  const couts: Couts = { lignes: [], frais: [] };
  for (const [rang, { modele, prix, devise }] of lignes.entries()) {
    const nombre = montant(prix, devise);
    if (!nombre) return `Ligne ${rang + 1} : le prix d'achat n'est pas valable en ${devise || "devise inconnue"}.`;
    couts.lignes.push({ modele, prix: nombre, devise });
  }
  for (const { nature, montant: saisi, devise } of frais) {
    if (!saisi || /^0+([.,]0*)?$/.test(saisi)) continue;
    const nombre = montant(saisi, devise);
    const nom = FRAIS.find((connu) => connu.nature === nature)?.nom;
    if (!nombre) return `${nom} : le montant n'est pas valable en ${devise || "devise inconnue"}.`;
    couts.frais.push({ nature, montant: nombre, devise });
  }
  return couts;
}

/** Sans `id`, l'envoi est créé. */
export async function enregistrerEnvoi(
  serveur: SupabaseClient,
  id: string | null,
  saisie: Saisie,
  devises: Devise[],
): Promise<{ erreur: string } | { id: string }> {
  const { reference, point, date, lignes } = saisie;
  if (!point || !/^\d{4}-\d{2}-\d{2}$/.test(date)) return { erreur: "Choisissez le point de vente et la date d'envoi." };
  if (reference.length > 40) return { erreur: "La référence fait 40 caractères au plus." };
  if (lignes.length === 0) return { erreur: "Ajoutez au moins un modèle." };
  const modeles = lignes.map(({ modele }) => modele);
  const incomplete = lignes.findIndex(({ modele, quantite }) => !modele || !/^\d{1,4}$/.test(quantite) || !Number(quantite));
  if (incomplete >= 0) {
    return { erreur: `Ligne ${incomplete + 1} : choisissez le modèle et une quantité de 1 à 9999.` };
  }
  const double = modeles.findIndex((modele, rang) => modeles.indexOf(modele) < rang);
  if (double >= 0) return { erreur: `Ligne ${double + 1} : ce modèle est déjà dans l'envoi. Changez sa quantité.` };
  const couts = preparerCouts(saisie, devises);
  if (typeof couts === "string") return { erreur: couts };

  const { data, error } = await serveur
    .rpc("enregistrer_envoi", {
      envoi: id,
      reference,
      point_de_vente: point,
      date_envoi: date,
      lignes: couts.lignes.map((ligne, rang) => ({ ...ligne, quantite: Number(lignes[rang].quantite) })),
      frais: couts.frais,
    })
    .abortSignal(delai());
  if (!error) return { id: data };
  if (error.code === "23505") return { erreur: `Un envoi porte déjà la référence « ${reference} ».` };
  return { erreur: motif(error, PANNE) };
}

/** Rend un message à afficher, ou null si les coûts sont corrigés. */
export async function corrigerCouts(
  serveur: SupabaseClient,
  envoi: string,
  saisie: Saisie,
  devises: Devise[],
): Promise<string | null> {
  const couts = preparerCouts(saisie, devises);
  if (typeof couts === "string") return couts;
  const { error } = await serveur.rpc("corriger_couts", { envoi, ...couts }).abortSignal(delai());
  return error && motif(error, "Les coûts n'ont pas pu être enregistrés. Réessayez.");
}

/** Rend un message à afficher, ou null si l'envoi est parti. */
export async function fairePartir(serveur: SupabaseClient, envoi: string): Promise<string | null> {
  const { error } = await serveur.rpc("faire_partir", { envoi }).abortSignal(delai());
  return error && motif(error, "Le départ n'a pas pu être enregistré. Réessayez.");
}

export type Scan = { erreur: string } | { code: string; modele: string; deja: boolean };

/** `modele` ne sert qu'aux étiquettes préparées à l'avance, qui n'en ont pas. */
export async function scannerDepart(
  serveur: SupabaseClient,
  envoi: string,
  saisie: string,
  modele: string,
): Promise<Scan> {
  const code = saisie.trim().toUpperCase();
  if (!code) return { erreur: "Scannez une étiquette ou tapez son code." };
  const { data, error } = await serveur
    .rpc("scanner_depart", { envoi, code, modele: modele || null })
    .abortSignal(delai())
    .single<{ modele_scanne: string; deja: boolean }>();
  if (error) return { erreur: motif(error, `Le téléphone ${code} n'a pas pu être enregistré. Scannez-le à nouveau.`) };
  return { code, modele: data.modele_scanne, deja: data.deja };
}

/** Rend un message à afficher, ou null si le téléphone est retiré. */
export async function retirerDuDepart(serveur: SupabaseClient, envoi: string, code: string): Promise<string | null> {
  const { error } = await serveur.rpc("retirer_du_depart", { envoi, code }).abortSignal(delai());
  return error && motif(error, `Le téléphone ${code} n'a pas pu être retiré. Réessayez.`);
}

/** Rend un message à afficher, ou null si la réception est rouverte. */
export async function rouvrirReception(serveur: SupabaseClient, envoi: string): Promise<string | null> {
  const { error } = await serveur.rpc("rouvrir_reception", { envoi }).abortSignal(delai());
  return error && motif(error, "La réception n'a pas pu être rouverte. Réessayez.");
}

/** Rend un message à afficher, ou null si la décision est enregistrée. */
export async function declarerManquant(
  serveur: SupabaseClient,
  envoi: string,
  code: string,
  perdu: boolean,
): Promise<string | null> {
  const { error } = await serveur.rpc("declarer_manquant", { envoi, code, perdu }).abortSignal(delai());
  return error && motif(error, `La décision sur ${code} n'a pas pu être enregistrée. Réessayez.`);
}

export type Reconnu = { modele: string; quantite: string; prix: string; devise: string };

/** Sans `reconnu`, le signalement est classé. La quantité et le prix ne servent qu'à un modèle absent de l'envoi. */
export async function traiterSignalement(
  serveur: SupabaseClient,
  signalement: string,
  reconnu: Reconnu | null,
  devises: Devise[],
): Promise<string | null> {
  const ligne = { modele: null as string | null, quantite: null as number | null, prix: null as string | null, devise: null as string | null };
  if (reconnu) {
    if (!reconnu.modele) return "Choisissez le modèle de ce produit.";
    ligne.modele = reconnu.modele;
    if (reconnu.quantite || reconnu.prix) {
      const devise = devises.find(({ code }) => code === reconnu.devise);
      const prix = devise && lireNombre(reconnu.prix, devise.decimales);
      if (!/^\d{1,4}$/.test(reconnu.quantite) || !Number(reconnu.quantite)) return "Donnez une quantité de 1 à 9999.";
      if (!devise || !prix) return `Le prix d'achat n'est pas valable en ${reconnu.devise || "devise inconnue"}.`;
      Object.assign(ligne, { quantite: Number(reconnu.quantite), prix, devise: devise.code });
    }
  }
  const { error } = await serveur.rpc("traiter_signalement", { signalement, ...ligne }).abortSignal(delai());
  return error && motif(error, "Ce signalement n'a pas pu être traité. Réessayez.");
}

/** Les téléphones partis de cet arrivage vers une autre boutique, par modèle : ils y ont été reçus. */
export async function lireTransferes(serveur: SupabaseClient, envoi: string): Promise<Map<string, number>> {
  const lignes = await lireTout<{ unite: { modele: string } }>((de, a) =>
    serveur
      .from("transfert_telephone")
      .select("unite(modele)")
      .eq("arrivage", envoi)
      .order("unite")
      .range(de, a)
      .abortSignal(delai())
      .overrideTypes<{ unite: { modele: string } }[], { merge: false }>(),
  );
  const parModele = new Map<string, number>();
  for (const { unite } of lignes) parModele.set(unite.modele, (parModele.get(unite.modele) ?? 0) + 1);
  return parModele;
}

/** Les étiquettes déjà attribuées à un modèle de cet envoi. */
export async function compterEtiquettes(serveur: SupabaseClient, envoi: string): Promise<number> {
  const { count, error } = await serveur
    .from("etiquette")
    .select("code, planche!inner(envoi)", { count: "exact", head: true })
    .eq("planche.envoi", envoi)
    .not("modele", "is", null)
    .abortSignal(delai());
  if (error) throw new Error(`Lecture des étiquettes : ${error.message}`);
  return count ?? 0;
}

export async function choisirEtiquetage(serveur: SupabaseClient, envoi: string, choix: string): Promise<string | null> {
  const { error } = await serveur.rpc("choisir_etiquetage", { envoi, choix }).abortSignal(delai());
  return error && motif(error, "Les codes n'ont pas pu être attribués. Réessayez.");
}

/** « ENV-2026-026 » après « ENV-2026-025 » : le numéro suivant de l'année de l'envoi. */
export function prochaineReference(references: string[], date: string): string {
  const prefixe = `ENV-${date.slice(0, 4)}-`;
  const numeros = references.map((r) => (r.startsWith(prefixe) ? Number(r.slice(prefixe.length)) || 0 : 0));
  return prefixe + String(Math.max(0, ...numeros) + 1).padStart(3, "0");
}

const SYMBOLES: Record<string, string> = { EUR: "€", USD: "$", CNY: "¥", XAF: "FCFA", XOF: "FCFA" };

/** « 1 865,00 € » ; sans `decimales`, les montants ronds s'écrivent sans virgule : « 555 € ». */
export function ecrireEnDevise(montant: number, devise: string, decimales?: number): string {
  const fixes = decimales ?? (Number.isInteger(montant) ? 0 : 2);
  const nombre = new Intl.NumberFormat("fr-FR", { minimumFractionDigits: fixes, maximumFractionDigits: fixes });
  return `${nombre.format(montant)} ${SYMBOLES[devise] ?? devise}`;
}

/** Ce que l'écran additionne pendant la saisie ; un champ illisible compte pour zéro. */
export function totaliser(lignes: { quantite: string; prix: string }[], frais: string[]) {
  const lire = (saisie: string) => Number(saisie.replace(/[^\d.,]/g, "").replace(",", ".")) || 0;
  const achat = lignes.reduce((total, { quantite, prix }) => total + lire(quantite) * lire(prix), 0);
  const approche = frais.reduce((total, montant) => total + lire(montant), 0);
  return { achat, approche, total: achat + approche, lire };
}
