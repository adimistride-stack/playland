import type { Metadata } from "next";
import Link from "next/link";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { nomDuModele } from "@/lib/envois";
import { ecrireDate, ecrireMontant } from "@/lib/prix";
import { lireVentes, lireVentesRefusees, VENTES_MAX } from "@/lib/ventes";
import { Carte, Cartes, Panneau } from "../panneau";

export const metadata: Metadata = { title: "Ventes" };

export default async function Ventes() {
  const { client } = await exigerAdministrateur();
  const [ventes, refusees, devises] = await Promise.all([
    lireVentes(client),
    lireVentesRefusees(client),
    lireDevises(client),
  ]);
  return (
    <>
      <h1 className="text-2xl font-bold">Ventes</h1>
      {refusees.length > 0 && (
        <Panneau titre="Ventes refusées, argent à vérifier" className="mt-4">
          <p className="mb-3">
            Faites sans Internet, elles n&apos;ont pas pu être enregistrées. Voyez avec le vendeur si le client a payé.
          </p>
          <Cartes>
            {refusees.map(({ id, faite_le, refus, vendeur, montant, devise }) => (
              <Carte key={id}>
                <p className="break-words">
                  {refus} {devise && montant > 0 && `Montant : ${ecrireMontant(montant, devise, devises)}.`}
                </p>
                <p className="text-sm text-muted-foreground">
                  {vendeur}, {ecrireDate(faite_le)}
                </p>
              </Carte>
            ))}
          </Cartes>
        </Panneau>
      )}
      <div className="mt-4">
        {ventes.length === 0 ? (
          <p className="text-muted-foreground">Aucune vente pour l&apos;instant.</p>
        ) : (
          <Cartes>
            {ventes.flatMap(({ id: vente, devise, vendue_le, point, vendeur, lignes }) =>
              lignes.map(({ id, quantite, prix, prix_catalogue, modele, unite, cout }) => (
                <Carte key={`${vente}-${id}`}>
                  <div>
                    <p className="font-semibold break-words">{nomDuModele(modele)}</p>
                    <p className="text-sm text-muted-foreground">{unite?.code ?? `Quantité : ${quantite}`}</p>
                    <p className="text-sm break-words text-muted-foreground">
                      {point.nom}, {vendeur.nom}, {ecrireDate(vendue_le)}
                    </p>
                  </div>
                  <div>
                    <p>
                      <span className="font-semibold">{ecrireMontant(prix * quantite, devise, devises)}</span>
                      {cout ? (
                        <span className={cout.benefice < 0 ? "text-destructive" : "text-muted-foreground"}>
                          , bénéfice {ecrireMontant(cout.benefice, cout.devise, devises)}
                        </span>
                      ) : (
                        <>
                          ,{" "}
                          <Link href="/devises" className="underline underline-offset-4">
                            taux à saisir
                          </Link>
                        </>
                      )}
                    </p>
                    {prix_catalogue !== null && prix_catalogue !== prix && (
                      <p className="text-sm">
                        Prix changé depuis : {ecrireMontant(prix_catalogue * quantite, devise, devises)}
                      </p>
                    )}
                  </div>
                </Carte>
              )),
            )}
          </Cartes>
        )}
        {ventes.length === VENTES_MAX && (
          <p className="mt-3 text-sm text-muted-foreground">Les {VENTES_MAX} dernières ventes.</p>
        )}
      </div>
    </>
  );
}
