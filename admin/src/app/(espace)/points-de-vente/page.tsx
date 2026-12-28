import type { Metadata } from "next";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { nomDuPays, PAYS } from "@/lib/pays";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { Formulaire } from "./formulaire";

export const metadata: Metadata = { title: "Points de vente" };

export default async function PointsDeVente() {
  const { client } = await exigerAdministrateur();
  const [points, devises] = await Promise.all([lirePointsDeVente(client), lireDevises(client)]);
  return (
    <>
      <h1 className="text-2xl font-bold">Points de vente</h1>
      {points.length === 0 ? (
        <p className="mt-4 text-muted-foreground">Aucun point de vente. Créez le premier ci-dessous.</p>
      ) : (
        <ul className="mt-4 max-w-2xl border-b">
          {points.map(({ id, nom, ville, pays, devise }) => (
            <li key={id} className="flex items-center justify-between gap-4 border-t py-3">
              <div className="min-w-0">
                <p className="font-semibold break-words">{nom}</p>
                <p className="text-sm break-words text-muted-foreground">
                  {ville}, {nomDuPays(pays)}
                </p>
              </div>
              <span className="font-semibold">{devise}</span>
            </li>
          ))}
        </ul>
      )}
      <h2 className="mt-10 mb-4 text-lg font-semibold">Nouveau point de vente</h2>
      <Formulaire pays={PAYS} devises={devises.map(({ code, libelle }) => ({ code, nom: `${libelle} (${code})` }))} />
    </>
  );
}
