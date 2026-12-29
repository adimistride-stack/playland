import type { Metadata } from "next";
import Form from "next/form";
import { Button } from "@/components/ui/button";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { lirePeriode, PERIODES } from "@/lib/pilotage";
import { ecrireMontant } from "@/lib/prix";
import { lireComptes, lireVersements, MOYENS, VERSEMENTS_MAX, type Versement } from "@/lib/versements";
import { Liste, Texte } from "../champs";
import { Carte, Cartes, Panneau } from "../panneau";
import { Actualiser } from "../stock/actualiser";
import { Reponse } from "./formulaire";

export const metadata: Metadata = { title: "Versements" };

const JOUR = new Intl.DateTimeFormat("fr-FR", { dateStyle: "medium", timeZone: "UTC" });

export default async function Versements({ searchParams }: PageProps<"/versements">) {
  const { client } = await exigerAdministrateur();
  const demande = await searchParams;
  const lire = (nom: string) => (typeof demande[nom] === "string" ? (demande[nom] as string) : "");
  const { periode, debut, fin } = lirePeriode(lire("periode"), lire("debut"), lire("fin"));
  const [comptes, attente, traites, devises] = await Promise.all([
    lireComptes(client, debut, fin),
    lireVersements(client, false),
    lireVersements(client, true),
    lireDevises(client),
  ]);
  const argent = (montant: number, devise: string) => ecrireMontant(montant, devise, devises);
  const entete = ({ vendeur, montant, devise, date_versement, moyen, id, recu }: Versement) => (
    <div>
      <p className="font-semibold break-words">
        {argent(montant, devise)}, {vendeur.nom}
      </p>
      <p className="text-sm text-muted-foreground">
        {JOUR.format(new Date(date_versement))}, {MOYENS[moyen]}
      </p>
      {recu && (
        <a href={`/photos/recus/${id}`} target="_blank" className="text-sm underline underline-offset-4">
          Voir la photo du reçu
        </a>
      )}
    </div>
  );
  return (
    <>
      <Actualiser />
      <h1 className="text-2xl font-bold">Versements</h1>
      <Form
        key={`${periode}-${debut}-${fin}`}
        action="/versements"
        className="mt-4 flex flex-wrap items-end gap-3 *:w-full sm:*:w-48"
      >
        <Liste
          nom="periode"
          libelle="Encaissements de"
          valeur={periode}
          choix={Object.entries(PERIODES).map(([code, nom]) => ({ code, nom }))}
        />
        <Texte nom="debut" libelle="Du (dates au choix)" type="date" valeur={debut} required={false} />
        <Texte nom="fin" libelle="Au" type="date" valeur={fin} required={false} />
        <Button type="submit" variant="outline" className="h-10 px-4 sm:w-auto! md:h-9">
          Afficher
        </Button>
      </Form>
      {attente.length > 0 && (
        <Panneau titre="À confirmer" className="mt-4">
          <Cartes>
            {attente.map((versement) => (
              <Carte key={versement.id}>
                {entete(versement)}
                <Reponse versement={versement.id} />
              </Carte>
            ))}
          </Cartes>
        </Panneau>
      )}
      <Panneau titre="Solde par vendeur" className="mt-4">
        {comptes.length === 0 ? (
          <p>Aucun vendeur.</p>
        ) : (
          <Cartes>
            {comptes.map(({ vendeur, nom, point, devise, encaisse, encaisse_total, verse }) => (
              <Carte key={vendeur}>
                <div>
                  <p className="font-semibold break-words">{nom}</p>
                  <p className="text-sm break-words text-muted-foreground">{point}</p>
                </div>
                <div>
                  <p className="text-sm text-muted-foreground">Reste dû</p>
                  <p className="text-2xl font-bold break-words">{argent(encaisse_total - verse, devise)}</p>
                  <p className="text-sm">Encaissé sur la période : {argent(encaisse, devise)}</p>
                  <p className="text-sm text-muted-foreground">
                    Au total : encaissé {argent(encaisse_total, devise)}, versé et confirmé {argent(verse, devise)}
                  </p>
                </div>
              </Carte>
            ))}
          </Cartes>
        )}
      </Panneau>
      <Panneau titre="Versements traités" className="mt-4">
        {traites.length === 0 ? (
          <p>Aucun versement traité.</p>
        ) : (
          <Cartes>
            {traites.map((versement) => (
              <Carte key={versement.id}>
                {entete(versement)}
                {versement.confirme_le ? (
                  <p className="text-sm">
                    Reçu
                    {versement.devise !== versement.devise_due &&
                      `, compté ${argent(versement.montant_du!, versement.devise_due)} au taux du jour du versement`}
                  </p>
                ) : (
                  <p className="text-sm font-semibold break-words text-destructive">Refusé : {versement.motif_refus}</p>
                )}
              </Carte>
            ))}
          </Cartes>
        )}
        {traites.length === VERSEMENTS_MAX && (
          <p className="mt-3 text-sm text-muted-foreground">Les {VERSEMENTS_MAX} derniers.</p>
        )}
      </Panneau>
    </>
  );
}
