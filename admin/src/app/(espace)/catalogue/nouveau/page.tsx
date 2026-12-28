import type { Metadata } from "next";
import Link from "next/link";
import { lireCategories, rangerCategories } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { Formulaire } from "../formulaire";

export const metadata: Metadata = { title: "Nouveau modèle" };

export default async function NouveauModele() {
  const { client } = await exigerAdministrateur();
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
        <Formulaire categories={categories.map(({ id, libelle }) => ({ code: id, nom: libelle }))} />
      )}
    </>
  );
}
