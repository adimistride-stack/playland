import type { Metadata } from "next";
import Link from "next/link";
import { lireModeles } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { listerVendeurs } from "@/lib/vendeurs";
import { Panneau } from "./panneau";

export const metadata: Metadata = { title: "Tableau de bord" };

export default async function TableauDeBord() {
  const { client, compte } = await exigerAdministrateur();
  const [devises, modeles, points, vendeurs] = await Promise.all([
    lireDevises(client),
    lireModeles(client),
    lirePointsDeVente(client),
    listerVendeurs(client),
  ]);
  const totaux = [
    { chemin: "/catalogue", libelle: "Modèles au catalogue", nombre: modeles.length },
    { chemin: "/points-de-vente", libelle: "Points de vente", nombre: points.length },
    { chemin: "/vendeurs", libelle: "Vendeurs actifs", nombre: vendeurs.filter(({ actif }) => actif).length },
  ];
  return (
    <>
      <h1 className="text-2xl font-bold">Tableau de bord</h1>
      <p className="mt-1 text-muted-foreground">Bonjour, {compte.nom}</p>
      <ul className="mt-4 grid gap-4 sm:grid-cols-3">
        {totaux.map(({ chemin, libelle, nombre }) => (
          <li key={chemin}>
            <Link
              href={chemin}
              className="flex h-full items-center justify-between gap-4 rounded-lg border bg-card p-4 outline-none hover:border-input focus-visible:ring-3 focus-visible:ring-ring/50"
            >
              <span className="text-muted-foreground">{libelle}</span>
              <span className="text-3xl font-bold">{nombre}</span>
            </Link>
          </li>
        ))}
      </ul>
      <Panneau titre="Devises disponibles" className="mt-4">
        {devises.length === 0 ? (
          <p>Aucune devise n&apos;est enregistrée.</p>
        ) : (
          <ul className="grid gap-x-6 gap-y-3 @xl:grid-cols-2 @4xl:grid-cols-3">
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
