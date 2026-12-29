import type { Metadata } from "next";
import Link from "next/link";
import { lireModeles } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { nomDuModele } from "@/lib/envois";
import { lirePlanches } from "@/lib/etiquettes";
import { ecrireDate } from "@/lib/prix";
import { Liste, Texte } from "../champs";
import { Colonne, Colonnes, Panneau } from "../panneau";
import { FormulairePlanche } from "./formulaire";
import { Impression } from "./impression";

export const metadata: Metadata = { title: "Étiquettes" };

export default async function Etiquettes() {
  const { client } = await exigerAdministrateur();
  const [planches, modeles] = await Promise.all([lirePlanches(client), lireModeles(client)]);
  const accessoires = modeles.filter(({ suivi }) => suivi === "quantite");
  return (
    <>
      <h1 className="text-2xl font-bold">Étiquettes</h1>
      <p className="mt-1 text-muted-foreground">
        Celles d&apos;un envoi s&apos;impriment depuis{" "}
        <Link href="/envois" className="font-semibold underline underline-offset-4">
          sa fiche
        </Link>
        .
      </p>
      <Colonnes>
        <Colonne>
          <Panneau titre="Étiquettes à l'avance">
            <p className="mb-3 text-sm text-muted-foreground">
              Sans modèle : elles se collent au départ ou à la réception, sur le téléphone de votre choix.
            </p>
            <FormulairePlanche />
            {planches.length > 0 && (
              <div className="mt-6 border-t pt-4">
                <Impression id="planche">
                  <div className="col-span-full">
                    <Liste
                      nom="planche"
                      libelle="Étiquettes préparées"
                      choix={planches.map(({ id, cree_le, nombre }) => ({
                        code: id,
                        nom: `${ecrireDate(cree_le)}, ${nombre} étiquettes`,
                      }))}
                      valeur={planches[0].id}
                    />
                  </div>
                </Impression>
              </div>
            )}
          </Panneau>
        </Colonne>
        <Colonne>
          <Panneau titre="Réimprimer une étiquette abîmée">
            <Impression id="abimee">
              <div className="col-span-full">
                <Texte
                  nom="code"
                  libelle="Code écrit sur l'étiquette"
                  autoComplete="off"
                  autoCapitalize="characters"
                  spellCheck={false}
                  maxLength={48}
                  placeholder="PL suivi de 8 caractères"
                />
              </div>
            </Impression>
          </Panneau>
          <Panneau titre="Accessoire">
            {accessoires.length === 0 ? (
              <p className="text-muted-foreground">Aucun modèle suivi par quantité au catalogue.</p>
            ) : (
              <Impression id="accessoire">
                <Liste
                  nom="modele"
                  libelle="Modèle"
                  choix={accessoires.map((modele) => ({ code: modele.id, nom: nomDuModele(modele) }))}
                />
                <div className="@3xl:col-span-2">
                  <Texte nom="nombre" id="nombre-accessoires" libelle="Nombre d'étiquettes" valeur="24" inputMode="numeric" autoComplete="off" maxLength={3} />
                </div>
              </Impression>
            )}
          </Panneau>
        </Colonne>
      </Colonnes>
    </>
  );
}
