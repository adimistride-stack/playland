import type { SupabaseClient } from "@supabase/supabase-js";
import { lireInventaires, lireRetours } from "./cas";
import { lireATraiter, lireEnvois } from "./envois";
import { consulterStock, filtrerStock, stockFaible } from "./stock";
import { etatDe, lirePrixAConfirmer, lireVentesRefusees, type Vente } from "./ventes";
import { lireComptes, lireVersements } from "./versements";

export type Tache = {
  cle: "prix" | "versements" | "receptions" | "stock" | "refusees" | "retours" | "inventaires";
  libelle: string;
  nombre: number;
  chemin: string;
  /** Ce que la ligne compte : la cloche retient ce qui a déjà été lu. */
  elements: string[];
};

/** Ce qui attend une décision : la carte « À traiter » et la cloche. `boutique` : null pour toutes. */
export async function lireTaches(
  client: SupabaseClient,
  boutique: { id: string; nom: string } | null,
  jour: string,
): Promise<Tache[]> {
  const [prix, versements, comptes, receptions, envois, stock, refusees, retours, inventaires] = await Promise.all([
    lirePrixAConfirmer(client),
    lireVersements(client, false),
    boutique ? lireComptes(client, jour, jour) : [],
    lireATraiter(client),
    boutique ? lireEnvois(client) : [],
    consulterStock(client),
    lireVentesRefusees(client),
    lireRetours(client),
    lireInventaires(client),
  ]);
  const ici = (point?: string) => !boutique || point === boutique.nom;
  const vendeurs = new Set(comptes.filter(({ point }) => ici(point)).map(({ nom }) => nom));
  const aDecider = receptions.filter(({ id }) => ici(envois.find((e) => e.id === id)?.point.nom));
  const aConfirmer = prix.filter(({ vente }) => ici(vente.point.nom));
  const taches: Omit<Tache, "nombre">[] = [
    {
      cle: "prix",
      libelle: "Prix à confirmer",
      elements: aConfirmer.map(({ id }) => id),
      chemin: aConfirmer.length === 1 ? `/ventes/${aConfirmer[0].vente.id}` : "/ventes",
    },
    {
      cle: "versements",
      libelle: "Versements à valider",
      elements: versements.filter(({ vendeur }) => !boutique || vendeurs.has(vendeur.nom)).map(({ id }) => id),
      chemin: "/versements",
    },
    {
      cle: "receptions",
      libelle: "Écarts de réception",
      elements: aDecider.map(({ id }) => id),
      chemin: aDecider.length === 1 ? `/envois/${aDecider[0].id}` : "/envois",
    },
    {
      cle: "stock",
      libelle: "Stock faible",
      elements: stockFaible(filtrerStock(stock, { point: boutique?.id })).map(({ modele, point }) => `${modele}:${point}`),
      chemin: "/stock",
    },
    {
      cle: "refusees",
      libelle: "Ventes refusées, argent à vérifier",
      // Le serveur ne dit pas de quelle boutique : elles restent toujours visibles.
      elements: refusees.map(({ id }) => id),
      chemin: "/ventes",
    },
    {
      cle: "retours",
      libelle: "Retours à décider",
      elements: retours.retours.filter(({ decision, point }) => !decision && ici(point)).map(({ id }) => id),
      chemin: "/retours",
    },
    {
      cle: "inventaires",
      libelle: "Écarts d'inventaire",
      elements: inventaires.filter(({ point, lignes }) => ici(point) && lignes.some((l) => !l.decision)).map(({ id }) => id),
      chemin: "/inventaires",
    },
  ];
  return taches.map((t) => ({ ...t, nombre: t.elements.length })).filter(({ nombre }) => nombre > 0);
}

export type DerniereVente = {
  id: string;
  numero: number;
  devise: string;
  vendue_le: string;
  point: string;
  vendeur: string;
  produit: string;
  photo: string | null;
  montant: number;
  etat: ReturnType<typeof etatDe>;
};

type Ligne = Vente["lignes"][number];
type Lue = Omit<Vente, "point" | "vendeur"> & { numero: number; point: { nom: string }; vendeur: { nom: string } };

/** Les dernières ventes non annulées ; un article rendu par le client ne compte plus. */
export async function lireDernieresVentes(client: SupabaseClient, point: string | null): Promise<DerniereVente[]> {
  const requete = client
    .from("vente")
    .select(
      "id, numero, devise, vendue_le, annulee_le, point:point_de_vente(nom), vendeur:profil!vente_vendeur_fkey(nom), " +
        "lignes:ligne_vente(quantite, prix, prix_affiche, decision, modele(nom, photo), retour(id))",
    )
    .is("annulee_le", null);
  const { data, error } = await (point ? requete.eq("point_de_vente", point) : requete)
    .order("vendue_le", { ascending: false })
    .order("id")
    .limit(12)
    .abortSignal(AbortSignal.timeout(10_000))
    .overrideTypes<Lue[], { merge: false }>();
  if (error) throw new Error(`Lecture des dernières ventes : ${error.message}`);
  return data
    .map((vente) => ({ ...vente, lignes: vente.lignes.filter(({ retour }: Ligne) => !retour) }))
    .filter(({ lignes }) => lignes.length > 0)
    .slice(0, 5)
    .map((vente) => {
      // Le plus cher donne son nom à la vente.
      const [premiere, ...autres] = vente.lignes.toSorted((a, b) => b.prix - a.prix);
      return {
        id: vente.id,
        numero: vente.numero,
        devise: vente.devise,
        vendue_le: vente.vendue_le,
        point: vente.point.nom,
        vendeur: vente.vendeur.nom,
        produit:
          premiere.modele.nom + (autres.length ? ` + ${autres.length} article${autres.length > 1 ? "s" : ""}` : ""),
        photo: premiere.modele.photo,
        montant: vente.lignes.reduce((total, l) => total + l.prix * l.quantite, 0),
        etat: etatDe(vente),
      };
    });
}
