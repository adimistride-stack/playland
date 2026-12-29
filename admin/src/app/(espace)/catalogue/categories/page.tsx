import type { Metadata } from "next";
import Link from "next/link";
import { lireCategories } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { CADRE, Panneau } from "../../panneau";
import { Formulaire } from "./formulaire";

export const metadata: Metadata = { title: "Catégories" };

export default async function Categories() {
  const { client } = await exigerAdministrateur();
  const categories = await lireCategories(client);
  const principales = categories.filter(({ parent }) => !parent);
  return (
    <>
      <Link href="/catalogue" className="text-sm underline underline-offset-4">
        Retour au catalogue
      </Link>
      <h1 className="mt-2 text-2xl font-bold">Catégories</h1>
      <Panneau titre="Nouvelle catégorie" className="mt-4">
        <Formulaire principales={principales.map(({ id, nom }) => ({ code: id, nom }))} />
      </Panneau>
      <div className="mt-4">
        {categories.length === 0 ? (
          <p className="text-muted-foreground">Aucune catégorie. Créez la première avec le formulaire ci-dessus.</p>
        ) : (
          <ul className={`divide-y px-4 text-sm ${CADRE}`}>
            {principales.map(({ id, nom }) => {
              const sous = categories.filter(({ parent }) => parent === id);
              return (
                <li key={id} className="flex flex-wrap justify-between gap-x-3 py-2.5">
                  <h2 className="font-semibold break-words">{nom}</h2>
                  <p className="min-w-0 break-words text-muted-foreground">
                    {sous.length === 0 ? "Aucune sous-catégorie" : sous.map((categorie) => categorie.nom).join(", ")}
                  </p>
                </li>
              );
            })}
          </ul>
        )}
      </div>
    </>
  );
}
