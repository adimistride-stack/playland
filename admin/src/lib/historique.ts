import type { SupabaseClient } from "@supabase/supabase-js";

/** Planche 11 : les opérations des téléphones, telles que le serveur les a reçues. */
export const GENRES = {
  vente: "Ventes",
  reception: "Réceptions",
  versement: "Versements",
  retour: "Retours",
  defectueux: "Produits défectueux",
  inventaire: "Inventaires",
};

export const ETATS = {
  conflit: ["Conflit", "rouge"],
  refusee: ["Refusée", "rouge"],
  annulee: ["Annulée", "orange"],
  reglee: ["Réglée", "vert"],
  validee: ["Validée", "vert"],
  synchronisee: ["Synchronisée", "vert"],
} as const;

export type Operation = {
  id: string;
  libelle: string;
  detail: string | null;
  /** Ceux d'un versement. */
  montant: number | null;
  devise: string | null;
  auteur: string;
  faite_le: string;
  recue_le: string;
  etat: keyof typeof ETATS;
};

export type Filtres = { genre: string; etat: string; debut: string; fin: string; recherche: string };

const DATE = /^20\d\d-\d{2}-\d{2}$/;

/** Ce que l'adresse demande, sans rien d'inconnu. */
export function lireFiltres(demande: (nom: string) => string): Filtres {
  const connu = (valeur: string, choix: object) => (Object.hasOwn(choix, valeur) ? valeur : "");
  const jour = (valeur: string) => (DATE.test(valeur) ? valeur : "");
  return {
    genre: connu(demande("genre"), GENRES),
    etat: connu(demande("etat"), ETATS),
    debut: jour(demande("debut")),
    fin: jour(demande("fin")),
    recherche: demande("q").trim().slice(0, 80),
  };
}

export async function lireHistorique(
  serveur: SupabaseClient,
  point: string | null,
  { genre, etat, debut, fin, recherche }: Filtres,
): Promise<Operation[]> {
  const { data, error } = await serveur
    .rpc("historique_operations", {
      point,
      genre: genre || null,
      etat: etat || null,
      debut: debut || null,
      fin: fin || null,
      recherche: recherche || null,
    })
    .abortSignal(AbortSignal.timeout(10_000));
  if (error) throw new Error(`Lecture de l'historique : ${error.message}`);
  return data;
}

/** « 10:28:04 » le jour même, précédé du jour sinon. */
export function heure(date: string, maintenant = new Date()) {
  const jour = new Intl.DateTimeFormat("fr-FR", { day: "2-digit", month: "2-digit", timeZone: "Europe/Paris" });
  const temps = new Intl.DateTimeFormat("fr-FR", { timeStyle: "medium", timeZone: "Europe/Paris" }).format(new Date(date));
  const autre = jour.format(new Date(date)) !== jour.format(maintenant);
  return autre ? `${jour.format(new Date(date))} ${temps}` : temps;
}
