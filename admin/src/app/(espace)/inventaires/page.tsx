import type { Metadata } from "next";
import { choixEcart, DECISIONS, lireInventaires } from "@/lib/cas";
import { exigerAdministrateur } from "@/lib/compte";
import { ecrireDate } from "@/lib/prix";
import { Choix } from "../choix";
import { Carte, Cartes, Panneau } from "../panneau";
import { Actualiser } from "../stock/actualiser";
import { repondre } from "./actions";

export const metadata: Metadata = { title: "Inventaires" };

export default async function Inventaires() {
  const { client } = await exigerAdministrateur();
  const inventaires = await lireInventaires(client);
  return (
    <>
      <Actualiser />
      <h1 className="text-2xl font-bold">Inventaires</h1>
      {inventaires.length === 0 && (
        <p className="mt-4 text-muted-foreground">
          Aucun inventaire pour l&apos;instant. Le vendeur en fait un depuis son application.
        </p>
      )}
      {inventaires.map(({ id, le, point, vendeur, attendus, comptes, lignes }) => (
        <Panneau key={id} titre={`${point}, ${ecrireDate(le)}`} className="mt-4">
          <p className="mb-3 text-sm text-muted-foreground">
            Compté par {vendeur}. Pièces attendues : {attendus}, comptées : {comptes}.
          </p>
          {lignes.length === 0 ? (
            <p>Aucun écart.</p>
          ) : (
            <Cartes>
              {lignes.map((ecart) => (
                <Carte key={ecart.id}>
                  <div>
                    <p className="font-semibold break-words">{ecart.nom ?? "Code inconnu"}</p>
                    {ecart.code && <p className="text-sm break-words text-muted-foreground">{ecart.code}</p>}
                    <p className="text-sm">
                      {ecart.attendu > ecart.compte
                        ? `Manque : ${ecart.attendu - ecart.compte}`
                        : `En trop : ${ecart.compte - ecart.attendu}`}
                      {ecart.code === null && `, attendu ${ecart.attendu}, compté ${ecart.compte}`}
                    </p>
                  </div>
                  {ecart.decision ? (
                    <p className="text-sm font-semibold">{DECISIONS[ecart.decision]}</p>
                  ) : (
                    <Choix action={repondre.bind(null, ecart.id)} choix={choixEcart(ecart)} />
                  )}
                </Carte>
              ))}
            </Cartes>
          )}
        </Panneau>
      ))}
    </>
  );
}
