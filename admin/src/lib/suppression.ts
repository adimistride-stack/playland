import type { SupabaseClient } from "@supabase/supabase-js";

export type Quoi = "point_de_vente" | "modele" | "categorie";

const REFUS: Record<string, string> = {
  contenu: "Elle contient encore des modèles ou des sous-catégories : supprimez-les d'abord.",
  vendeurs: "Des vendeurs y travaillent : changez leur point de vente ou désactivez-les d'abord.",
  stock: "Il reste du stock ou un envoi en cours : videz-le d'abord.",
};

/** Rend un message à afficher, ou null si la suppression est faite. */
export async function supprimer(
  serveur: SupabaseClient,
  quoi: Quoi,
  id: string,
): Promise<string | null> {
  const demande = {
    point_de_vente: () => serveur.rpc("supprimer_point_de_vente", { point: id }),
    modele: () => serveur.rpc("supprimer_modele", { article: id }),
    categorie: () => serveur.rpc("supprimer_categorie", { rayon: id }),
  }[quoi]();
  const { data, error } = await demande.abortSignal(AbortSignal.timeout(10_000));
  if (error) return "La suppression n'a pas abouti. Réessayez.";
  return REFUS[data as string] ?? null;
}
