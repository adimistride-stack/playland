import type { SupabaseClient } from "@supabase/supabase-js";
import { lireModeles } from "@/lib/catalogue";
import { lireDevises } from "@/lib/devises";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { lireDeviseReference, lireTaux } from "@/lib/prix";

/** Les listes du formulaire « Préparer un envoi ». */
export async function lirePreparation(client: SupabaseClient) {
  const [points, modeles, devises, reference, taux] = await Promise.all([
    lirePointsDeVente(client),
    lireModeles(client),
    lireDevises(client),
    lireDeviseReference(client),
    lireTaux(client),
  ]);
  return {
    points: points.map(({ id, nom, devise }) => ({ id, nom, devise })),
    modeles: modeles.map(({ id, nom, description, photo, suivi }) => ({
      id,
      nom,
      description,
      photo,
      parUnite: suivi === "unite",
    })),
    devises: devises.map(({ code, libelle, decimales }) => ({ code, libelle, decimales })),
    reference,
    taux: Object.fromEntries(taux.map((t) => [t.devise, t.taux])),
  };
}
