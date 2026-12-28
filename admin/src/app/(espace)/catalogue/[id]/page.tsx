import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { lireCategories, lireModele, rangerCategories } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { Formulaire } from "../formulaire";

export const metadata: Metadata = { title: "Modèle" };

export default async function FicheModele({ params }: PageProps<"/catalogue/[id]">) {
  const { client } = await exigerAdministrateur();
  const { id } = await params;
  const [modele, categories] = await Promise.all([lireModele(client, id), lireCategories(client)]);
  if (!modele) notFound();
  return (
    <>
      <h1 className="text-2xl font-bold break-words">
        {modele.marque} {modele.nom}
      </h1>
      <Formulaire
        modele={modele}
        categories={rangerCategories(categories).map(({ id: code, libelle }) => ({ code, nom: libelle }))}
      />
    </>
  );
}
