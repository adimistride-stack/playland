import type { Metadata } from "next";
import Form from "next/form";
import { Button } from "@/components/ui/button";
import { lirePertes, NATURES, totaliserPertes } from "@/lib/cas";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { lirePeriode, PERIODES } from "@/lib/pilotage";
import { ecrireDate, ecrireMontant } from "@/lib/prix";
import { Liste, Texte } from "../champs";
import { Carte, Cartes, Panneau } from "../panneau";
import { Actualiser } from "../stock/actualiser";

export const metadata: Metadata = { title: "Pertes" };

export default async function PagePertes({ searchParams }: PageProps<"/pertes">) {
  const { client } = await exigerAdministrateur();
  const demande = await searchParams;
  const lire = (nom: string) => (typeof demande[nom] === "string" ? (demande[nom] as string) : "");
  const { periode, debut, fin } = lirePeriode(lire("periode"), lire("debut"), lire("fin"));
  const [{ devise, pertes, a_perte, benefice, stock }, devises] = await Promise.all([
    lirePertes(client, debut, fin),
    lireDevises(client),
  ]);
  const ecrire = (montant: number) => ecrireMontant(montant, devise, devises);
  const total = totaliserPertes(pertes);
  return (
    <>
      <Actualiser />
      <h1 className="text-2xl font-bold">Pertes</h1>
      <Form
        key={`${periode}-${debut}-${fin}`}
        action="/pertes"
        className="mt-4 flex flex-wrap items-end gap-3 *:w-full sm:*:w-48"
      >
        <Liste
          nom="periode"
          libelle="Période"
          valeur={periode}
          choix={Object.entries(PERIODES).map(([code, nom]) => ({ code, nom }))}
        />
        <Texte nom="debut" libelle="Du (dates au choix)" type="date" valeur={debut} required={false} />
        <Texte nom="fin" libelle="Au" type="date" valeur={fin} required={false} />
        <Button type="submit" variant="outline" className="h-10 px-4 sm:w-auto! md:h-9">
          Afficher
        </Button>
      </Form>
      <ul className="mt-4 grid gap-3 sm:grid-cols-3">
        {[
          { libelle: "Bénéfice des ventes", montant: benefice },
          { libelle: "Produits perdus, volés ou défectueux", montant: total.cout },
          { libelle: "Bénéfice net", montant: benefice - total.cout },
        ].map(({ libelle, montant }) => (
          <li key={libelle} className="rounded-lg border bg-card p-3">
            <h2 className="text-sm text-muted-foreground">{libelle}</h2>
            <p className="text-2xl font-bold break-words">{ecrire(montant)}</p>
          </li>
        ))}
      </ul>
      {total.inconnus > 0 && (
        <p className="mt-3 text-sm">Total incomplet : {total.inconnus} pièce(s) perdue(s) sans coût ou sans taux.</p>
      )}
      <Panneau titre="Produits sortis en perte" className="mt-4">
        {pertes.length === 0 ? (
          <p>Aucune perte sur cette période.</p>
        ) : (
          <Cartes>
            {pertes.map(({ le, nature, point, nom, code, quantite, cout }, rang) => (
              <Carte key={rang}>
                <div>
                  <p className="font-semibold break-words">{nom}</p>
                  <p className="text-sm text-muted-foreground">{code ?? `Quantité : ${quantite}`}</p>
                  <p className="text-sm break-words text-muted-foreground">
                    {point}, {ecrireDate(le)}
                  </p>
                </div>
                <p className="text-sm">
                  <span className="font-semibold">{NATURES[nature]}</span>,{" "}
                  {cout === null ? "coût inconnu" : ecrire(cout)}
                </p>
              </Carte>
            ))}
          </Cartes>
        )}
      </Panneau>
      <Panneau titre="Ventes à perte" className="mt-4">
        {a_perte.length === 0 ? (
          <p>Aucune vente sous le coût d&apos;achat.</p>
        ) : (
          <>
            <p className="mb-3 text-sm text-muted-foreground">Déjà retirées du bénéfice des ventes.</p>
            <Cartes>
              {a_perte.map(({ le, point, nom, code, quantite, perte }, rang) => (
                <Carte key={rang}>
                  <div>
                    <p className="font-semibold break-words">{nom}</p>
                    <p className="text-sm text-muted-foreground">{code ?? `Quantité : ${quantite}`}</p>
                    <p className="text-sm break-words text-muted-foreground">
                      {point}, {ecrireDate(le)}
                    </p>
                  </div>
                  <p className="text-sm font-semibold text-destructive">
                    {perte === null ? "Taux à saisir" : `Perdu : ${ecrire(perte)}`}
                  </p>
                </Carte>
              ))}
            </Cartes>
          </>
        )}
      </Panneau>
      <Panneau titre="Valeur du stock aujourd'hui" className="mt-4">
        {stock.length === 0 ? (
          <p>Aucun produit en stock.</p>
        ) : (
          <Cartes>
            {stock.map(({ point, nom, pieces, cout, vente, potentiel, inconnus }) => (
              <Carte key={point}>
                <p className="font-semibold break-words">{nom}</p>
                <div>
                  <p className="text-sm text-muted-foreground">Au coût d&apos;achat, frais compris</p>
                  <p className="text-2xl font-bold break-words">{ecrire(cout)}</p>
                  <p className="text-sm">Au prix de vente : {ecrire(vente)}</p>
                  <p className="text-sm">Bénéfice potentiel : {ecrire(potentiel)}</p>
                  <p className="text-sm text-muted-foreground">
                    Pièces : {pieces}
                    {inconnus > 0 && `, dont ${inconnus} sans coût ou sans prix, non comptées en entier`}
                  </p>
                </div>
              </Carte>
            ))}
          </Cartes>
        )}
      </Panneau>
    </>
  );
}
