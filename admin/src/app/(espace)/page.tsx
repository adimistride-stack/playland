import type { Metadata } from "next";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";

export const metadata: Metadata = { title: "Tableau de bord" };

export default async function TableauDeBord() {
  const { client, compte } = await exigerAdministrateur();
  const devises = await lireDevises(client);
  return (
    <>
      <h1 className="text-2xl font-bold">Tableau de bord</h1>
      <p className="mt-1 text-muted-foreground">Bonjour, {compte.nom}</p>
      <h2 className="mt-8 mb-2 font-semibold">Devises disponibles</h2>
      {devises.length === 0 ? (
        <p>Aucune devise n&apos;est enregistrée.</p>
      ) : (
        <ul className="max-w-md">
          {devises.map(({ code, libelle }) => (
            <li key={code} className="flex border-t py-3">
              <span className="w-16 font-semibold">{code}</span>
              {libelle}
            </li>
          ))}
        </ul>
      )}
    </>
  );
}
