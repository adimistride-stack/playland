import type { Metadata } from "next";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { ecrireDate, ecrireTaux, lireDeviseReference, lireHistoriqueTaux, lireTaux } from "@/lib/prix";
import { Carte, Cartes, Colonnes, Panneau } from "../panneau";
import { FormulaireReference, FormulaireTaux } from "./formulaires";

export const metadata: Metadata = { title: "Devises et taux" };

export default async function Devises() {
  const { client } = await exigerAdministrateur();
  const [devises, taux, historique, reference] = await Promise.all([
    lireDevises(client),
    lireTaux(client),
    lireHistoriqueTaux(client),
    lireDeviseReference(client),
  ]);
  return (
    <>
      <h1 className="text-2xl font-bold">Devises et taux</h1>
      <div className="mt-4">
        <Cartes>
          {devises
            .filter(({ code }) => code !== "EUR")
            .map(({ code, libelle }) => {
              const actuel = taux.find(({ devise }) => devise === code);
              return (
                <Carte key={code}>
                  <div className="flex flex-wrap items-baseline gap-x-2">
                    <h2 className="font-semibold">{libelle}</h2>
                    <p className={actuel ? "text-sm text-muted-foreground" : "text-sm font-semibold"}>
                      {actuel ? `Depuis le ${ecrireDate(actuel.debut)}` : "Taux à saisir"}
                    </p>
                  </div>
                  <FormulaireTaux devise={code} taux={actuel && ecrireTaux(actuel.taux)} />
                </Carte>
              );
            })}
        </Cartes>
      </div>
      <Colonnes>
        <Panneau titre="Devise de référence">
          <FormulaireReference
            devises={devises.map(({ code, libelle }) => ({ code, nom: `${libelle} (${code})` }))}
            reference={reference}
          />
        </Panneau>
        <Panneau titre="Historique des taux">
          <ul className="divide-y">
            {historique.map(({ id, devise, taux: valeur, debut, auteur }) => (
              <li key={id} className="grid grid-cols-2 gap-x-4 py-3 first:pt-0 last:pb-0 @2xl:grid-cols-3">
                <span className="font-semibold">
                  1 EUR = {ecrireTaux(valeur)} {devise}
                </span>
                <span className="text-right @2xl:text-left">{ecrireDate(debut)}</span>
                <span className="col-span-full text-sm text-muted-foreground @2xl:col-span-1 @2xl:text-right">
                  {auteur?.nom ?? "Parité fixe, à l'installation"}
                </span>
              </li>
            ))}
          </ul>
        </Panneau>
      </Colonnes>
    </>
  );
}
