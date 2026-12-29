import type { Metadata } from "next";
import Link from "next/link";
import { boutiqueChoisie } from "@/lib/boutique";
import { exigerAdministrateur } from "@/lib/compte";
import { aujourdhui, FRAIS, lireEnvois, prochaineReference } from "@/lib/envois";
import { Panneau } from "../../panneau";
import { lirePreparation } from "../donnees";
import { Preparation } from "../preparation";

export const metadata: Metadata = { title: "Préparer un envoi" };

export default async function NouvelEnvoi() {
  const { client } = await exigerAdministrateur();
  const [{ points, modeles, devises, reference, taux }, envois, choisie] = await Promise.all([
    lirePreparation(client),
    lireEnvois(client),
    boutiqueChoisie(),
  ]);
  const manque =
    points.length === 0
      ? { chemin: "/points-de-vente", texte: "Créez d'abord un point de vente" }
      : modeles.length === 0 && { chemin: "/catalogue/nouveau", texte: "Créez d'abord un modèle au catalogue" };
  if (manque) {
    return (
      <Panneau>
        <Link href={manque.chemin} className="font-semibold underline underline-offset-4">
          {manque.texte}
        </Link>
      </Panneau>
    );
  }
  const date = aujourdhui();
  return (
    <Preparation
      saisie={{
        reference: prochaineReference(
          envois.map((envoi) => envoi.reference),
          date,
        ),
        point: choisie ?? (points.length === 1 ? points[0].id : ""),
        date,
        lignes: [{ modele: "", quantite: "", prix: "", devise: reference }],
        frais: FRAIS.map(({ nature }) => ({ nature, montant: "", devise: reference })),
      }}
      points={points}
      modeles={modeles}
      devises={devises}
      taux={taux}
      etiquetage="depart"
      attribues={0}
    />
  );
}
