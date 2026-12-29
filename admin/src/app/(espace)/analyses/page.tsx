import type { Metadata } from "next";
import Form from "next/form";
import Link from "next/link";
import { Button } from "@/components/ui/button";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { analyser, evolution, grouper, lirePeriode, perdu, PERIODES, totaliser } from "@/lib/pilotage";
import { ecrireMontant } from "@/lib/prix";
import { Liste, Texte } from "../champs";
import { Panneau } from "../panneau";
import { Actualiser } from "../stock/actualiser";
import { Classement, Evolution } from "./graphiques";

export const metadata: Metadata = { title: "Analyses" };

export default async function Analyses({ searchParams }: PageProps<"/analyses">) {
  const { client } = await exigerAdministrateur();
  const demande = await searchParams;
  const lire = (nom: string) => (typeof demande[nom] === "string" ? (demande[nom] as string) : "");
  const { periode, debut, fin } = lirePeriode(lire("periode"), lire("debut"), lire("fin"));
  const [{ devise, lignes, pertes, invendus }, devises] = await Promise.all([analyser(client, debut, fin), lireDevises(client)]);
  const ecrire = (montant: number) => ecrireMontant(montant, devise, devises);
  const totaux = totaliser(lignes);
  const produits = grouper(lignes, (l) => [l.modele, l.nom]);
  return (
    <>
      <Actualiser />
      <h1 className="text-2xl font-bold">Analyses</h1>
      {/* La clé remet les champs à ce que dit l'adresse. */}
      <Form
        key={`${periode}-${debut}-${fin}`}
        action="/analyses"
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
      <ul className="mt-4 grid gap-3 sm:grid-cols-2 sm:*:last:col-span-2 xl:grid-cols-5 xl:*:last:col-span-1">
        {[
          { libelle: "Chiffre d'affaires", valeur: ecrire(totaux.ca) },
          { libelle: "Bénéfice", valeur: ecrire(totaux.benefice) },
          { libelle: "Pertes", valeur: ecrire(perdu(pertes)) },
          { libelle: "Bénéfice net", valeur: ecrire(totaux.benefice - perdu(pertes)) },
          { libelle: "Articles vendus", valeur: totaux.quantite },
        ].map(({ libelle, valeur }) => (
          <li key={libelle} className="rounded-lg border bg-card p-3">
            <h2 className="text-sm text-muted-foreground">{libelle}</h2>
            <p className="text-2xl font-bold break-words">{valeur}</p>
          </li>
        ))}
      </ul>
      {(totaux.sans_ca > 0 || totaux.sans_benefice > 0) && (
        <p className="mt-3 text-sm">
          Totaux incomplets : {Math.max(totaux.sans_ca, totaux.sans_benefice)} article(s) sans taux de change ou sans
          coût.{" "}
          <Link href="/devises" className="underline underline-offset-4">
            Saisir les taux
          </Link>
        </p>
      )}
      <Evolution points={evolution(lignes, debut, fin)} ecrire={ecrire} />
      <div className="mt-4 grid gap-4 xl:grid-cols-2">
        <Classement titre="Produits les plus vendus" groupes={produits} par="quantite" ecrire={ecrire} />
        <Classement titre="Produits les plus rentables" groupes={produits} par="benefice" ecrire={ecrire} />
        <Classement
          titre="Par catégorie"
          groupes={grouper(lignes, (l) => [l.categorie, l.categorie_nom])}
          par="ca"
          ecrire={ecrire}
        />
        <Classement
          titre="Par vendeur"
          groupes={grouper(lignes, (l) => [l.vendeur, l.vendeur_nom])}
          par="ca"
          ecrire={ecrire}
        />
        <Classement
          titre="Par point de vente"
          groupes={grouper(lignes, (l) => [l.point, l.point_nom])}
          par="ca"
          ecrire={ecrire}
        />
        <Panneau titre="Produits qui ne se vendent pas">
          {invendus.length === 0 ? (
            <p className="text-muted-foreground">Tout ce qui est en stock s&apos;est vendu au moins une fois.</p>
          ) : (
            <ul className="divide-y">
              {invendus.slice(0, 10).map(({ modele, nom, stock }) => (
                <li key={modele} className="flex justify-between gap-3 py-1.5">
                  <Link href={`/catalogue/${modele}`} className="min-w-0 break-words hover:underline">
                    {nom}
                  </Link>
                  <span className="shrink-0 text-sm">En stock : {stock}</span>
                </li>
              ))}
            </ul>
          )}
          {invendus.length > 10 && <p className="mt-3 text-sm text-muted-foreground">10 sur {invendus.length}.</p>}
        </Panneau>
      </div>
    </>
  );
}
