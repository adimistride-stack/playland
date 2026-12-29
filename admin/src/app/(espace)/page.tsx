import type { Metadata } from "next";
import Link from "next/link";
import { lireModeles } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { lireATraiter } from "@/lib/envois";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { consulterStock, stockFaible } from "@/lib/stock";
import { listerVendeurs } from "@/lib/vendeurs";
import { lirePrixAConfirmer, lireVentesRefusees } from "@/lib/ventes";
import { Cartes, CASE, Panneau } from "./panneau";
import { StockFaible } from "./stock/faible";

export const metadata: Metadata = { title: "Tableau de bord" };

export default async function TableauDeBord() {
  const { client, compte } = await exigerAdministrateur();
  const [aTraiter, devises, modeles, points, vendeurs, refusees, aConfirmer, stock] = await Promise.all([
    lireATraiter(client),
    lireDevises(client),
    lireModeles(client),
    lirePointsDeVente(client),
    listerVendeurs(client),
    lireVentesRefusees(client),
    lirePrixAConfirmer(client),
    consulterStock(client),
  ]);
  const ventesATraiter = [
    { libelle: "Ventes refusées, argent à vérifier", nombre: refusees.length },
    { libelle: "Prix à confirmer", nombre: aConfirmer.length },
  ].filter(({ nombre }) => nombre > 0);
  const totaux = [
    { chemin: "/catalogue", libelle: "Modèles au catalogue", nombre: modeles.length },
    { chemin: "/points-de-vente", libelle: "Points de vente", nombre: points.length },
    { chemin: "/vendeurs", libelle: "Vendeurs actifs", nombre: vendeurs.filter(({ actif }) => actif).length },
  ];
  return (
    <>
      <h1 className="text-2xl font-bold">Tableau de bord</h1>
      <p className="mt-1 text-muted-foreground">Bonjour, {compte.nom}</p>
      <ul className="mt-4 grid gap-3 sm:grid-cols-3">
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
        <Panneau titre="Ventes à traiter" className="mt-4">
          <Cartes>
            {ventesATraiter.map(({ libelle, nombre }) => (
              <li key={libelle}>
                <Link href="/ventes" className={CASE}>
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
