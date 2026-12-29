import type { Metadata } from "next";
import Link from "next/link";
import { lireCategories } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { CADRE, Panneau } from "../../panneau";
import { Supprimer } from "../../suppression/bouton";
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
                <li key={id} className="grid gap-1 py-2.5">
                  <div className="flex items-center justify-between gap-3">
                    <h2 className="min-w-0 font-semibold break-words">{nom}</h2>
                    <Supprimer quoi="categorie" id={id} nom={nom} reduit />
                  </div>
                  {sous.length === 0 && <p className="text-muted-foreground">Aucune sous-catégorie</p>}
                  {sous.map((categorie) => (
                    <div key={categorie.id} className="flex items-center justify-between gap-3 pl-4">
                      <span className="min-w-0 break-words text-muted-foreground">{categorie.nom}</span>
                      <Supprimer quoi="categorie" id={categorie.id} nom={categorie.nom} reduit />
                    </div>
                  ))}
                </li>
              );
            })}
          </ul>
        )}
      </div>
    </>
  );
}
