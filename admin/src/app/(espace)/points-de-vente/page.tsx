import type { Metadata } from "next";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { nomDuPays, PAYS } from "@/lib/pays";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { AvecFormulaire, Carte, Cartes, Panneau } from "../panneau";
import { Formulaire } from "./formulaire";

export const metadata: Metadata = { title: "Points de vente" };

export default async function PointsDeVente() {
  const { client } = await exigerAdministrateur();
  const [points, devises] = await Promise.all([lirePointsDeVente(client), lireDevises(client)]);
  return (
    <>
      <h1 className="text-2xl font-bold">Points de vente</h1>
      <AvecFormulaire>
        {points.length === 0 ? (
          <p className="text-muted-foreground">Aucun point de vente. Créez le premier avec le formulaire.</p>
        ) : (
          <Cartes>
            {points.map(({ id, nom, ville, pays, devise }) => (
              <Carte key={id}>
                <div className="flex items-center justify-between gap-4">
                  <div className="min-w-0">
                    <p className="font-semibold break-words">{nom}</p>
                    <p className="text-sm break-words text-muted-foreground">
                      {ville}, {nomDuPays(pays)}
                    </p>
                  </div>
                  <span className="font-semibold">{devise}</span>
                </div>
              </Carte>
            ))}
          </Cartes>
        )}
        <Panneau titre="Nouveau point de vente">
          <Formulaire
            pays={PAYS}
            devises={devises.map(({ code, libelle }) => ({ code, nom: `${libelle} (${code})` }))}
          />
        </Panneau>
      </AvecFormulaire>
    </>
  );
}
