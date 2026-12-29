import type { Metadata } from "next";
import Link from "next/link";
import { redirect } from "next/navigation";
import { lireCategories, rangerCategories } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { Formulaire } from "../formulaire";

export const metadata: Metadata = { title: "Nouveau modèle" };

/** Un produit signalé pendant une réception arrive ici avec son code et son envoi. */
export default async function NouveauModele({ searchParams }: PageProps<"/catalogue/nouveau">) {
  const { client } = await exigerAdministrateur();
  const { code, envoi } = await searchParams;
  // Seul le retour vers un envoi garde ce formulaire ; sinon tout se saisit au même endroit.
  if (typeof envoi !== "string") redirect("/stock/ajouter");
  const categories = rangerCategories(await lireCategories(client));
  return (
    <>
      <h1 className="text-2xl font-bold">Nouveau modèle</h1>
      {categories.length === 0 ? (
        <p className="mt-4">
          Un modèle appartient à une catégorie.{" "}
          <Link href="/catalogue/categories" className="font-semibold underline underline-offset-4">
            Créez d&apos;abord une catégorie
          </Link>
          .
        </p>
      ) : (
        <div className="mt-4">
          <Formulaire
            categories={categories.map(({ id, libelle }) => ({ code: id, nom: libelle }))}
            codes={typeof code === "string" ? code : undefined}
            envoi={envoi}
          />
        </div>
      )}
    </>
  );
}
