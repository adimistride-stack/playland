import type { SupabaseClient } from "@supabase/supabase-js";
import { boutiqueChoisie } from "./boutique";
import { lirePertes, NATURES } from "./cas";
import { lireModeles } from "./catalogue";
import { analyser, grouper, lirePeriode, nbVentes, perdu, rentabilite, totaliser, type LigneAnalyse } from "./pilotage";
import type { Feuille } from "./pilotage-export";
import { lirePointsDeVente } from "./points-de-vente";
import { ecrireDate } from "./prix";

export type Demande = { periode: string; debut: string; fin: string; categorie: string; vendeur: string };

export function lireDemande(lire: (nom: string) => string | null | undefined): Demande {
  return {
    periode: lire("periode") || "30j",
    debut: lire("debut") ?? "",
    fin: lire("fin") ?? "",
    categorie: lire("categorie") ?? "",
    vendeur: lire("vendeur") ?? "",
  };
}

const parNom = (a: { nom: string }, b: { nom: string }) => a.nom.localeCompare(b.nom);

/** Les chiffres de la page Rapports, pour le point de vente choisi dans l'en-tête. */
export async function lireRapport(client: SupabaseClient, demande: Demande) {
  const { periode, debut, fin } = lirePeriode(demande.periode, demande.debut, demande.fin);
  const { categorie, vendeur } = demande;
  const [analyse, cas, modeles, points, choisi] = await Promise.all([
    analyser(client, debut, fin),
    lirePertes(client, debut, fin),
    lireModeles(client),
    lirePointsDeVente(client),
    boutiqueChoisie(),
  ]);
  const boutique = points.find((p) => p.id === choisi);
  const [point, nomPoint] = [boutique?.id ?? null, boutique?.nom];
  const ici = <T extends { point: string }>(liste: T[]) => liste.filter((l) => !point || l.point === point);
  const choisies = <T extends { categorie: string }>(liste: T[]) =>
    liste.filter((l) => !categorie || l.categorie === categorie);

  const toutes: LigneAnalyse[] = analyse.lignes;
  const lignes = choisies(ici(toutes)).filter((l) => !vendeur || l.vendeur === vendeur);
  const totaux = totaliser(lignes);
  // Une perte n'est le fait d'aucune vente : elle ne se range sous aucun vendeur.
  const pertes = vendeur ? 0 : perdu(choisies(ici(analyse.pertes)));
  const grouperAvecVentes = (cle: (l: LigneAnalyse) => [string, string]) =>
    grouper(lignes, cle)
      .map((g) => ({ ...g, ventes: nbVentes(lignes.filter((l) => cle(l)[0] === g.id)) }))
      .sort((a, b) => b.ca - a.ca);
  const boutiques = ici(cas.stock);
  const somme = (champ: "cout" | "vente" | "potentiel" | "pieces" | "inconnus") =>
    boutiques.reduce((total, s) => total + s[champ], 0);
  const choixDe = (cle: (l: LigneAnalyse) => [string, string]) =>
    grouper(toutes, cle)
      .map(({ id, nom }) => ({ code: id, nom }))
      .sort(parNom);

  return {
    periode,
    debut,
    fin,
    point,
    devise: analyse.devise,
    totaux,
    pertes,
    net: totaux.benefice - pertes,
    boutiques: grouperAvecVentes((l) => [l.point, l.point_nom]),
    produits: grouperAvecVentes((l) => [l.modele, l.nom]).map((g) => ({
      ...g,
      photo: modeles.find((m) => m.id === g.id)?.photo ?? null,
      rentabilite: rentabilite(g),
    })),
    categories: grouperAvecVentes((l) => [l.categorie, l.categorie_nom]),
    vendeurs: grouperAvecVentes((l) => [l.vendeur, l.vendeur_nom]),
    stock: {
      cout: somme("cout"),
      vente: somme("vente"),
      potentiel: somme("potentiel"),
      pieces: somme("pieces"),
      inconnus: somme("inconnus"),
    },
    invendus: choisies(ici(analyse.invendus)).map((i) => ({
      ...i,
      photo: modeles.find((m) => m.id === i.modele)?.photo ?? null,
    })),
    // Le détail des pertes et des ventes à perte ne porte que le nom de la boutique.
    sorties: cas.pertes.filter((p) => !point || p.point === nomPoint),
    aPerte: cas.a_perte.filter((v) => !point || v.point === nomPoint),
    choix: {
      categories: choixDe((l) => [l.categorie, l.categorie_nom]),
      vendeurs: choixDe((l) => [l.vendeur, l.vendeur_nom]),
    },
  };
}

export type Rapport = Awaited<ReturnType<typeof lireRapport>>;

export const TITRES = ["Vendus", "Ventes", "CA", "Bénéfice net"];

/** Les tableaux du rapport, tels que le PDF et Excel les reprennent. */
export function tableaux(r: Rapport): Feuille[] {
  const rond = (n: number) => Math.round(n * 100) / 100;
  const groupes = (nom: string, titre: string, liste: Rapport["categories"]): Feuille => ({
    nom,
    rangees: [[titre, ...TITRES], ...liste.map((g) => [g.nom, g.quantite, g.ventes, rond(g.ca), rond(g.benefice)])],
  });
  return [
    {
      nom: "Synthèse",
      rangees: [
        ["Du", r.debut],
        ["Au", r.fin],
        ["Devise", r.devise],
        ["Chiffre d'affaires", rond(r.totaux.ca)],
        ["Pertes constatées", rond(r.pertes)],
        ["Bénéfice net", rond(r.net)],
        ["Valeur du stock au coût d'achat, frais inclus", rond(r.stock.cout)],
        ["Valeur du stock au prix de vente", rond(r.stock.vente)],
        ["Bénéfice potentiel", rond(r.stock.potentiel)],
        ["Articles en stock", r.stock.pieces],
      ],
    },
    groupes("Boutiques", "Point de vente", r.boutiques),
    groupes("Produits", "Produit", r.produits),
    groupes("Catégories", "Catégorie", r.categories),
    groupes("Vendeurs", "Vendeur", r.vendeurs),
    {
      nom: "Produits sans vente",
      rangees: [["Produit", "Point de vente", "En stock"], ...r.invendus.map((i) => [i.nom, i.point_nom, i.stock])],
    },
    {
      nom: "Pertes",
      rangees: [
        ["Date", "Nature", "Produit", "Point de vente", "Coût"],
        ...r.sorties.map((s) => [ecrireDate(s.le), NATURES[s.nature], s.nom, s.point, s.cout === null ? "inconnu" : rond(s.cout)]),
      ],
    },
  ];
}
