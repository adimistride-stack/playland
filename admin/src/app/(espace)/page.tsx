import type { Metadata } from "next";
import Link from "next/link";
import { compterCas } from "@/lib/cas";
import { lireModeles } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { lireATraiter, nomDuModele } from "@/lib/envois";
import { aujourdhui, analyser, debutMois, debutSemaine, lireValeurStock, perdu, totaliser } from "@/lib/pilotage";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { ecrireDate, ecrireMontant } from "@/lib/prix";
import { consulterStock, stockFaible } from "@/lib/stock";
import { listerVendeurs } from "@/lib/vendeurs";
import { lireVersements } from "@/lib/versements";
import { lirePrixAConfirmer, lireVentes, lireVentesRefusees } from "@/lib/ventes";
import { Carte, Cartes, CASE, Panneau } from "./panneau";
import { Actualiser } from "./stock/actualiser";
import { StockFaible } from "./stock/faible";

export const metadata: Metadata = { title: "Tableau de bord" };

export default async function TableauDeBord() {
  const { client, compte } = await exigerAdministrateur();
  const jour = aujourdhui();
  const [semaine, mois] = [debutSemaine(jour), debutMois(jour)];
  const [aTraiter, devises, modeles, points, vendeurs, refusees, aConfirmer, stock, ventes, analyse, valeur, versements, cas] = await Promise.all([
    lireATraiter(client),
    lireDevises(client),
    lireModeles(client),
    lirePointsDeVente(client),
    listerVendeurs(client),
    lireVentesRefusees(client),
    lirePrixAConfirmer(client),
    consulterStock(client),
    lireVentes(client),
    analyser(client, semaine < mois ? semaine : mois, jour),
    lireValeurStock(client),
    lireVersements(client, false),
    compterCas(client),
  ]);
  const periodes = [
    { libelle: "Aujourd'hui", depuis: jour },
    { libelle: "Cette semaine", depuis: semaine },
    { libelle: "Ce mois", depuis: mois },
  ].map(({ libelle, depuis }) => ({
    libelle,
    pertes: perdu(analyse.pertes, depuis),
    ...totaliser(analyse.lignes.filter((ligne) => ligne.jour >= depuis)),
  }));
  const argent = (montant: number) => ecrireMontant(montant, analyse.devise, devises);
  // Un article rendu par le client ne compte plus, comme dans les totaux.
  const dernieres = ventes
    .filter(({ annulee_le }) => !annulee_le)
    .map((vente) => ({ ...vente, lignes: vente.lignes.filter(({ retour }) => !retour) }))
    .filter(({ lignes }) => lignes.length > 0)
    .slice(0, 8);
  const ventesATraiter = [
    { chemin: "/ventes", libelle: "Ventes refusées, argent à vérifier", nombre: refusees.length },
    { chemin: "/ventes", libelle: "Prix à confirmer", nombre: aConfirmer.length },
    { chemin: "/versements", libelle: "Versements à confirmer", nombre: versements.length },
    { chemin: "/retours", libelle: "Retours à décider", nombre: cas.retours },
    { chemin: "/inventaires", libelle: "Écarts d'inventaire à traiter", nombre: cas.ecarts },
  ].filter(({ nombre }) => nombre > 0);
  const totaux = [
    { chemin: "/catalogue", libelle: "Modèles au catalogue", nombre: modeles.length },
    { chemin: "/points-de-vente", libelle: "Points de vente", nombre: points.length },
    { chemin: "/vendeurs", libelle: "Vendeurs actifs", nombre: vendeurs.filter(({ actif }) => actif).length },
  ];
  return (
    <>
      <Actualiser />
      <h1 className="text-2xl font-bold">Tableau de bord</h1>
      <p className="mt-1 text-muted-foreground">Bonjour, {compte.nom}</p>
      <ul className="mt-4 grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
        {periodes.map(({ libelle, quantite, ca, benefice, pertes, sans_benefice, sans_ca }) => (
          <li key={libelle} className="rounded-lg border bg-card p-3">
            <h2 className="text-sm text-muted-foreground">{libelle}</h2>
            <p className="text-2xl font-bold break-words">{argent(ca)}</p>
            <p className="text-sm">
              Bénéfice <span className={benefice < 0 ? "font-semibold text-destructive" : "font-semibold"}>{argent(benefice)}</span>
            </p>
            {pertes > 0 && (
              <Link href="/pertes" className="block text-sm underline underline-offset-4">
                Net après pertes : {argent(benefice - pertes)}
              </Link>
            )}
            <p className="text-sm text-muted-foreground">Articles vendus : {quantite}</p>
            {(sans_benefice > 0 || sans_ca > 0) && (
              <Link href="/devises" className="text-sm underline underline-offset-4">
                Incomplet : taux ou coût manquant
              </Link>
            )}
          </li>
        ))}
        <li className="rounded-lg border bg-card p-3">
          <h2 className="text-sm text-muted-foreground">Valeur du stock</h2>
          <p className="text-2xl font-bold break-words">{ecrireMontant(valeur.valeur, valeur.devise, devises)}</p>
          <p className="text-sm">Au coût d&apos;achat, frais compris</p>
          <p className="text-sm text-muted-foreground">
            Pièces en stock : {valeur.pieces}
            {valeur.inconnus > 0 && `, dont ${valeur.inconnus} sans coût connu`}
          </p>
        </li>
      </ul>
      <ul className="mt-3 grid gap-3 sm:grid-cols-3">
        {totaux.map(({ chemin, libelle, nombre }) => (
          <li key={chemin}>
            <Link
              href={chemin}
              className="flex h-full items-center gap-3 rounded-lg border bg-card p-3 outline-none hover:border-input focus-visible:ring-3 focus-visible:ring-ring/50"
            >
              <span className="text-3xl font-bold">{nombre}</span>
              <span className="text-muted-foreground">{libelle}</span>
            </Link>
          </li>
        ))}
      </ul>
      {ventesATraiter.length > 0 && (
        <Panneau titre="À traiter" className="mt-4">
          <Cartes>
            {ventesATraiter.map(({ chemin, libelle, nombre }) => (
              <li key={libelle}>
                <Link href={chemin} className={CASE}>
                  {libelle} : <span className="font-semibold">{nombre}</span>
                </Link>
              </li>
            ))}
          </Cartes>
        </Panneau>
      )}
      <StockFaible alertes={stockFaible(stock)} />
      {aTraiter.length > 0 && (
        <Panneau titre="Réceptions à traiter" className="mt-4">
          <Cartes>
            {aTraiter.map(({ id, reference, manquants, signalements }) => (
              <li key={id}>
                <Link href={`/envois/${id}`} className={CASE}>
                  <span className="block font-semibold break-words">{reference}</span>
                  {manquants > 0 && <span className="block">Téléphones manquants : {manquants}</span>}
                  {signalements > 0 && <span className="block">Produits signalés : {signalements}</span>}
                </Link>
              </li>
            ))}
          </Cartes>
        </Panneau>
      )}
      <Panneau titre="Dernières ventes" className="mt-4">
        {dernieres.length === 0 ? (
          <p>Aucune vente pour l&apos;instant.</p>
        ) : (
          <Cartes>
            {dernieres.map(({ id, devise, vendue_le, point, vendeur, lignes }) => (
              <Carte key={id}>
                <div>
                  <p className="font-semibold break-words">
                    {lignes.map(({ modele }) => nomDuModele(modele)).join(", ")}
                  </p>
                  <p className="text-sm break-words text-muted-foreground">
                    {point.nom}, {vendeur.nom}, {ecrireDate(vendue_le)}
                  </p>
                </div>
                <p className="font-semibold">
                  {ecrireMontant(lignes.reduce((total, l) => total + l.prix * l.quantite, 0), devise, devises)}
                </p>
              </Carte>
            ))}
          </Cartes>
        )}
      </Panneau>
      <Panneau titre="Devises disponibles" className="mt-4">
        {devises.length === 0 ? (
          <p>Aucune devise n&apos;est enregistrée.</p>
        ) : (
          <ul className="grid grid-cols-[repeat(auto-fill,minmax(min(100%,14rem),1fr))] gap-x-6 gap-y-2">
            {devises.map(({ code, libelle }) => (
              <li key={code} className="flex">
                <span className="w-16 shrink-0 font-semibold">{code}</span>
                {libelle}
              </li>
            ))}
          </ul>
        )}
      </Panneau>
    </>
  );
}
