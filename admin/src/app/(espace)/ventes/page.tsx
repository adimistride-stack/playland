import type { Metadata } from "next";
import Link from "next/link";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { nomDuModele } from "@/lib/envois";
import { ecrireDate, ecrireMontant } from "@/lib/prix";
import {
  lireDelaiAnnulation,
  lirePrixAConfirmer,
  lireVentes,
  lireVentesRefusees,
  PAIEMENTS,
  VENTES_MAX,
} from "@/lib/ventes";
import { Carte, Cartes, Panneau } from "../panneau";
import { FormulaireDelai, ReponsePrix, TraiterRefusee } from "./formulaires";

export const metadata: Metadata = { title: "Ventes" };

export default async function Ventes() {
  const { client } = await exigerAdministrateur();
  const [ventes, refusees, aConfirmer, minutes, devises] = await Promise.all([
    lireVentes(client),
    lireVentesRefusees(client),
    lirePrixAConfirmer(client),
    lireDelaiAnnulation(client),
    lireDevises(client),
  ]);
  return (
    <>
      <h1 className="text-2xl font-bold">Ventes</h1>
      <div className="mt-4 max-w-sm">
        <FormulaireDelai minutes={minutes} />
      </div>
      {refusees.length > 0 && (
        <Panneau titre="Ventes refusées, argent à vérifier" className="mt-4">
          <p className="mb-3">
            Faites sans Internet, elles n&apos;ont pas pu être enregistrées. Voyez avec le vendeur si le client a payé.
          </p>
          <Cartes>
            {refusees.map(({ id, faite_le, refus, vendeur, montant, devise, conflits }) => (
              <Carte key={id}>
                <div>
                  <p className="font-semibold break-words">
                    {refus} {devise && montant > 0 && `Montant : ${ecrireMontant(montant, devise, devises)}.`}
                  </p>
                  <p className="text-sm text-muted-foreground">
                    {vendeur}, {ecrireDate(faite_le)}
                  </p>
                  {conflits.map((conflit) => (
                    <p key={conflit.code} className="text-sm break-words">
                      Première vente de {conflit.code}, {conflit.modele} : {conflit.vendeur},{" "}
                      {ecrireDate(conflit.vendue_le)}
                    </p>
                  ))}
                </div>
                <TraiterRefusee vente={id} conflits={conflits} />
              </Carte>
            ))}
          </Cartes>
        </Panneau>
      )}
      {aConfirmer.length > 0 && (
        <Panneau titre="Prix à confirmer" className="mt-4">
          <Cartes>
            {aConfirmer.map(({ id, quantite, prix, prix_affiche, motif_prix, modele, unite, vente }) => (
              <Carte key={id}>
                <div>
                  <p className="font-semibold break-words">{nomDuModele(modele)}</p>
                  <p className="text-sm text-muted-foreground">{unite?.code ?? `Quantité : ${quantite}`}</p>
                  <p className="text-sm break-words text-muted-foreground">
                    {vente.point.nom}, {vente.vendeur.nom}, {ecrireDate(vente.vendue_le)}
                  </p>
                  <p className="mt-2">
                    Payé <span className="font-semibold">{ecrireMontant(prix * quantite, vente.devise, devises)}</span>{" "}
                    au lieu de {ecrireMontant(prix_affiche * quantite, vente.devise, devises)}
                  </p>
                  {motif_prix && <p className="text-sm break-words">Motif : {motif_prix}</p>}
                </div>
                <ReponsePrix ligne={id} />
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
            {ventes.flatMap(({ id: vente, devise, vendue_le, point, vendeur, lignes, ...etat }) =>
              lignes.map(({ id, quantite, prix, prix_catalogue, modele, unite, cout, retour, ...negocie }) => (
                <Carte key={`${vente}-${id}`}>
                  <div>
                    <p className="font-semibold break-words">{nomDuModele(modele)}</p>
                    <p className="text-sm text-muted-foreground">{unite?.code ?? `Quantité : ${quantite}`}</p>
                    <p className="text-sm break-words text-muted-foreground">
                      {point.nom}, {vendeur.nom}, {ecrireDate(vendue_le)}
                    </p>
                    <p className="text-sm text-muted-foreground">
                      {etat.paiement ? PAIEMENTS[etat.paiement] : "Paiement non renseigné"}
                      {lignes.length > 1 && `, vente de ${lignes.length} articles`}
                    </p>
                  </div>
                  <div>
                    <p>
                      <span className={etat.annulee_le || retour ? "line-through" : "font-semibold"}>
                        {ecrireMontant(prix * quantite, devise, devises)}
                      </span>
                      {etat.annulee_le || retour ? null : cout ? (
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
                    {retour && (
                      <Link href="/retours" className="block text-sm font-semibold underline underline-offset-4">
                        Retourné par le client
                      </Link>
                    )}
                    {etat.annulee_le && (
                      <p className="text-sm font-semibold break-words text-destructive">
                        Annulée le {ecrireDate(etat.annulee_le)} : {etat.motif_annulation}
                      </p>
                    )}
                    {negocie.prix_affiche !== null ? (
                      <p className="text-sm break-words">
                        {negocie.decision === "confirme"
                          ? "Prix confirmé"
                          : negocie.decision === "conteste"
                            ? "Prix contesté"
                            : "Prix à confirmer"}
                        , affiché {ecrireMontant(negocie.prix_affiche * quantite, devise, devises)}
                        {negocie.motif_prix && `. Motif : ${negocie.motif_prix}`}
                        {negocie.reponse && `. Réponse : ${negocie.reponse}`}
                      </p>
                    ) : (
                      prix_catalogue !== null &&
                      prix_catalogue !== prix && (
                        <p className="text-sm">
                          Prix changé depuis : {ecrireMontant(prix_catalogue * quantite, devise, devises)}
                        </p>
                      )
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
