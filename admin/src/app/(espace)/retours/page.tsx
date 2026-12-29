import type { Metadata } from "next";
import { lireRetours, type Retour } from "@/lib/cas";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { ecrireDate, ecrireMontant } from "@/lib/prix";
import { Choix } from "../choix";
import { Carte, Cartes, Panneau } from "../panneau";
import { Actualiser } from "../stock/actualiser";
import { repondre } from "./actions";

export const metadata: Metadata = { title: "Retours" };

export default async function Retours() {
  const { client } = await exigerAdministrateur();
  const [{ retours, defauts }, devises] = await Promise.all([lireRetours(client), lireDevises(client)]);
  const attente = retours.filter(({ decision }) => !decision);
  const traites = retours.filter(({ decision }) => decision);
  const fiche = ({ nom, code, point, vendeur, le, motif, montant, prix, devise, par_vendeur }: Retour) => (
    <div>
      <p className="font-semibold break-words">{nom}</p>
      <p className="text-sm text-muted-foreground">{code}</p>
      <p className="text-sm break-words text-muted-foreground">
        {point}, {vendeur}, {ecrireDate(le)}
      </p>
      <p className="text-sm break-words">Motif : {motif}</p>
      <p className="text-sm">
        Remboursé {ecrireMontant(montant, devise, devises)} sur {ecrireMontant(prix, devise, devises)}
        {montant > 0 && (par_vendeur ? ", déduit de ce que doit le vendeur" : ", hors de la caisse du vendeur")}
      </p>
    </div>
  );
  return (
    <>
      <Actualiser />
      <h1 className="text-2xl font-bold">Retours</h1>
      <Panneau titre="À décider" className="mt-4">
        {attente.length === 0 ? (
          <p>Aucun retour n&apos;attend de décision.</p>
        ) : (
          <Cartes>
            {attente.map((retour) => (
              <Carte key={retour.id}>
                {fiche(retour)}
                <Choix
                  action={repondre.bind(null, retour.id)}
                  choix={[
                    { code: "stock", nom: "Remettre en stock" },
                    { code: "defectueux", nom: "Défectueux" },
                  ]}
                />
              </Carte>
            ))}
          </Cartes>
        )}
      </Panneau>
      <Panneau titre="Produits défectueux déclarés" className="mt-4">
        {defauts.length === 0 ? (
          <p>Aucune déclaration.</p>
        ) : (
          <Cartes>
            {defauts.map(({ id, nom, code, quantite, point, vendeur, le, commentaire }) => (
              <Carte key={id}>
                <div>
                  <p className="font-semibold break-words">{nom}</p>
                  <p className="text-sm text-muted-foreground">{code ?? `Quantité : ${quantite}`}</p>
                  <p className="text-sm break-words text-muted-foreground">
                    {point}, {vendeur}, {ecrireDate(le)}
                  </p>
                  <p className="text-sm break-words">{commentaire}</p>
                  <a href={`/photos/defauts/${id}`} target="_blank" className="text-sm underline underline-offset-4">
                    Voir la photo
                  </a>
                </div>
              </Carte>
            ))}
          </Cartes>
        )}
      </Panneau>
      {traites.length > 0 && (
        <Panneau titre="Retours traités" className="mt-4">
          <Cartes>
            {traites.map((retour) => (
              <Carte key={retour.id}>
                {fiche(retour)}
                <p className="text-sm font-semibold">
                  {retour.decision === "stock" ? "Remis en stock" : "Passé en défectueux"}
                </p>
              </Carte>
            ))}
          </Cartes>
        </Panneau>
      )}
    </>
  );
}
