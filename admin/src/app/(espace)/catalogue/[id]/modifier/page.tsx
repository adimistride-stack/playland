import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { lireCategories, lireModele, rangerCategories } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { Formulaire } from "../../formulaire";

export const metadata: Metadata = { title: "Modifier le modèle" };

export default async function ModifierModele({ params }: PageProps<"/catalogue/[id]/modifier">) {
  const { client } = await exigerAdministrateur();
  const { id } = await params;
  const [modele, categories] = await Promise.all([lireModele(client, id), lireCategories(client)]);
  if (!modele) notFound();
  return (
    <>
      <h1 className="mb-4 text-2xl font-bold break-words">{modele.nom}</h1>
      <Formulaire
        modele={modele}
        categories={rangerCategories(categories).map(({ id: code, libelle }) => ({ code, nom: libelle }))}
      />
    </>
  );
}
