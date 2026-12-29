import type { Metadata } from "next";
import Link from "next/link";
import { lireModeles } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { UnAppareil, UnExcel } from "./formulaires";

export const metadata: Metadata = { title: "Stock de départ" };

export default async function Ajouter() {
  const { client } = await exigerAdministrateur();
  const [points, modeles, devises] = await Promise.all([
    lirePointsDeVente(client),
    lireModeles(client),
    lireDevises(client),
  ]);
  return (
    <>
      <h1 className="text-2xl font-bold">Stock de départ</h1>
      {points.length === 0 ? (
        <p className="mt-4">
          Créez d&apos;abord la boutique dans{" "}
          <Link href="/points-de-vente" className="underline underline-offset-4">
            Points de vente
          </Link>
          .
        </p>
      ) : (
        <div className="mt-4 grid items-start gap-4 xl:grid-cols-2">
          <UnAppareil
            points={points.map(({ id, nom }) => ({ code: id, nom }))}
            devises={devises.map(({ code }) => ({ code, nom: code }))}
            modeles={modeles.filter(({ suivi }) => suivi === "unite").map(({ marque, nom }) => `${marque} ${nom}`)}
          />
          <UnExcel points={points.map(({ id, nom }) => ({ code: id, nom }))} />
        </div>
      )}
    </>
  );
}
