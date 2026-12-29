import type { Metadata } from "next";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { ecrireDate, ecrireTaux, lireDeviseReference, lireHistoriqueTaux, lireTaux } from "@/lib/prix";
import { Carte, Panneau } from "../panneau";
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
      <div className="mt-4 sm:w-[28rem]">
        <FormulaireReference
          devises={devises.map(({ code, libelle }) => ({ code, nom: `${libelle} (${code})` }))}
          reference={reference}
        />
      </div>
      <div className="mt-4">
        <ul className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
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
        </ul>
      </div>
      <Panneau titre="Historique des taux" className="mt-4">
        <ul className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          {historique.map(({ id, devise, taux: valeur, debut, auteur }) => (
            <li key={id} className="grid rounded-lg border p-3">
              <span className="font-semibold">
                1 EUR = {ecrireTaux(valeur)} {devise}
              </span>
              <span className="text-sm">{ecrireDate(debut)}</span>
              <span className="text-sm text-muted-foreground">{auteur?.nom ?? "Parité fixe, à l'installation"}</span>
            </li>
          ))}
        </ul>
      </Panneau>
    </>
  );
}
