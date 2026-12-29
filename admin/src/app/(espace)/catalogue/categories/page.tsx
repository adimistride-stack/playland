import type { Metadata } from "next";
import Link from "next/link";
import { lireCategories } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { AvecFormulaire, Carte, Cartes, Panneau } from "../../panneau";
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
      <AvecFormulaire>
        {categories.length === 0 ? (
          <p className="text-muted-foreground">Aucune catégorie. Créez la première avec le formulaire.</p>
        ) : (
          <Cartes>
            {principales.map(({ id, nom }) => {
              const sous = categories.filter(({ parent }) => parent === id);
              return (
                <Carte key={id}>
                  <div>
                    <h2 className="font-semibold break-words">{nom}</h2>
                    <p className="text-sm break-words text-muted-foreground">
                      {sous.length === 0 ? "Aucune sous-catégorie" : sous.map((categorie) => categorie.nom).join(", ")}
                    </p>
                  </div>
                </Carte>
              );
            })}
          </Cartes>
        )}
        <Panneau titre="Nouvelle catégorie">
          <Formulaire principales={principales.map(({ id, nom }) => ({ code: id, nom }))} />
        </Panneau>
      </AvecFormulaire>
    </>
  );
}
