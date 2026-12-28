import type { Metadata } from "next";
import Link from "next/link";
import { lireModeles } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { aujourdhui, FRAIS, nomDuModele } from "@/lib/envois";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { lireDeviseReference } from "@/lib/prix";
import { Panneau } from "../../panneau";
import { FormulaireEnvoi } from "../formulaire";

export const metadata: Metadata = { title: "Nouvel envoi" };

export default async function NouvelEnvoi() {
  const { client } = await exigerAdministrateur();
  const [points, modeles, devises, reference] = await Promise.all([
    lirePointsDeVente(client),
    lireModeles(client),
    lireDevises(client),
    lireDeviseReference(client),
  ]);
  const manque =
    points.length === 0
      ? { chemin: "/points-de-vente", texte: "Créez d'abord un point de vente" }
      : modeles.length === 0 && { chemin: "/catalogue/nouveau", texte: "Créez d'abord un modèle au catalogue" };
  return (
    <>
      <h1 className="mb-4 text-2xl font-bold">Nouvel envoi</h1>
      {manque ? (
        <Panneau>
          <Link href={manque.chemin} className="font-semibold underline underline-offset-4">
            {manque.texte}
          </Link>
        </Panneau>
      ) : (
        <FormulaireEnvoi
          saisie={{
            reference: "",
            point: points.length === 1 ? points[0].id : "",
            date: aujourdhui(),
            lignes: [{ modele: "", quantite: "", prix: "", devise: reference }],
            frais: FRAIS.map(({ nature }) => ({ nature, montant: "", devise: reference })),
          }}
          points={points.map(({ id, nom, ville }) => ({ code: id, nom: `${nom}, ${ville}` }))}
          modeles={modeles.map((modele) => ({ code: modele.id, nom: nomDuModele(modele) }))}
          devises={devises.map(({ code, libelle }) => ({ code, nom: `${libelle} (${code})` }))}
        />
      )}
    </>
  );
}
