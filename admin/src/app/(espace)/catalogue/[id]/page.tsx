import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { lireCategories, lireModele, rangerCategories } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { convertirPrix, ecrireDate, ecrireMontant, lireDeviseReference, lirePrix } from "@/lib/prix";
import { Colonne, Colonnes, Panneau } from "../../panneau";
import { Formulaire } from "../formulaire";
import { FormulairePrix } from "../prix";
import { FormulaireSeuil } from "../seuil";

export const metadata: Metadata = { title: "Modèle" };

export default async function FicheModele({ params }: PageProps<"/catalogue/[id]">) {
  const { client } = await exigerAdministrateur();
  const { id } = await params;
  const [modele, categories] = await Promise.all([lireModele(client, id), lireCategories(client)]);
  if (!modele) notFound();
  const [prix, convertis, devises, reference] = await Promise.all([
    lirePrix(client, id),
    convertirPrix(client, id),
    lireDevises(client),
    lireDeviseReference(client),
  ]);
  const actuel = prix.at(0);
  return (
    <>
      <h1 className="text-2xl font-bold break-words">
        {modele.marque} {modele.nom}
      </h1>
      <Colonnes>
        <Colonne>
          <Panneau titre="Prix de vente">
            {actuel ? (
              <dl className="mb-4 grid grid-cols-[repeat(auto-fill,minmax(min(100%,12rem),1fr))] gap-4">
                <div>
                  <dt className="text-sm text-muted-foreground">En vigueur</dt>
                  <dd className="text-2xl font-bold">{ecrireMontant(actuel.montant, actuel.devise, devises)}</dd>
                </div>
                {convertis.map(({ devise, montant }) => (
                  <div key={devise}>
                    <dt className="text-sm text-muted-foreground">Au taux du jour, en {devise}</dt>
                    <dd className="text-2xl">
                      {montant === null ? (
                        <Link href="/devises" className="text-base font-semibold underline underline-offset-4">
                          Taux à saisir
                        </Link>
                      ) : (
                        ecrireMontant(montant, devise, devises)
                      )}
                    </dd>
                  </div>
                ))}
              </dl>
            ) : (
              <p className="mb-4 text-muted-foreground">Aucun prix pour l&apos;instant.</p>
            )}
            <FormulairePrix
              modele={modele.id}
              devises={devises.map(({ code, libelle }) => ({ code, nom: `${libelle} (${code})` }))}
              devise={actuel?.devise ?? reference}
            />
            {prix.length > 0 && (
              <>
                <h3 className="mt-6 mb-3 font-semibold">Historique des prix</h3>
                <ul className="divide-y border-t">
                  {prix.map(({ id: cle, montant, devise, debut, auteur }) => (
                    <li key={cle} className="grid grid-cols-2 gap-x-4 py-3 last:pb-0 @2xl:grid-cols-3">
                      <span className="font-semibold">{ecrireMontant(montant, devise, devises)}</span>
                      <span className="text-right @2xl:text-left">{ecrireDate(debut)}</span>
                      <span className="col-span-full text-sm text-muted-foreground @2xl:col-span-1 @2xl:text-right">
                        {auteur?.nom}
                      </span>
                    </li>
                  ))}
                </ul>
              </>
            )}
          </Panneau>
          <Panneau titre="Alerte de stock faible">
            <FormulaireSeuil modele={modele.id} seuil={modele.seuil_alerte} />
          </Panneau>
        </Colonne>
        <Colonne>
          <Formulaire
            modele={modele}
            categories={rangerCategories(categories).map(({ id: code, libelle }) => ({ code, nom: libelle }))}
          />
        </Colonne>
      </Colonnes>
    </>
  );
}
