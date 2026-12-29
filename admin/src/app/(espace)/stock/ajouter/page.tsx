import type { Metadata } from "next";
import Link from "next/link";
import { lireCategories, lireModeles, rangerCategories } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lirePrixActuels } from "@/lib/prix";
import { lirePreparation } from "../../envois/donnees";
import { AjoutArticle } from "./article";
import { UnExcel } from "./formulaires";

export const metadata: Metadata = { title: "Ajouter un article" };

export default async function Ajouter({ searchParams }: PageProps<"/stock/ajouter">) {
  const { client } = await exigerAdministrateur();
  const { code } = await searchParams;
  const [{ points, devises, reference, taux }, modeles, categories, prix] = await Promise.all([
    lirePreparation(client),
    lireModeles(client),
    lireCategories(client),
    lirePrixActuels(client),
  ]);
  const actuels = new Map(prix.map(({ modele, ...p }) => [modele, p]));
  return (
    <>
      <h1 className="text-2xl font-bold">Ajouter un article</h1>
      {points.length === 0 && (
        <p className="mt-4">
          Créez d&apos;abord la boutique dans{" "}
          <Link href="/points-de-vente" className="underline underline-offset-4">
            Points de vente
          </Link>{" "}
          pour ajouter du stock.
        </p>
      )}
      <div className="mt-4 grid gap-4">
        <AjoutArticle
          modeles={modeles.map(({ id, marque, nom, suivi, codes }) => ({
            id,
            marque,
            nom,
            suivi,
            codes,
            prix: actuels.get(id),
          }))}
          categories={rangerCategories(categories).map(({ id, libelle }) => ({ code: id, nom: libelle }))}
          points={points.map(({ id, nom, devise }) => ({ code: id, nom, devise }))}
          devises={devises}
          reference={reference}
          taux={taux}
          codeLu={typeof code === "string" ? code : ""}
        />
        {points.length > 0 && <UnExcel points={points.map(({ id, nom }) => ({ code: id, nom }))} />}
      </div>
    </>
  );
}
