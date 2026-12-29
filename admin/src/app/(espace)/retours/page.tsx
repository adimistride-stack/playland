import { cn } from "cn";
import type { Metadata } from "next";
import Link from "next/link";
import { boutiqueChoisie, reference } from "@/lib/boutique";
import { lireRetours, type Retour } from "@/lib/cas";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { ecrireDate } from "@/lib/prix";
import { LieuAriane } from "../entete";
import { argentDe } from "../inventaires/chiffres";
import { Badge, CADRE, Vignette } from "../panneau";
import { Actualiser } from "../stock/actualiser";
import { Decision } from "./decision";

export const metadata: Metadata = { title: "Retours" };

const etat = ({ decision }: Retour) =>
  decision === null
    ? (["Décision en attente", "orange"] as const)
    : decision === "stock"
      ? (["Remis en stock", "vert"] as const)
      : (["Classé défectueux", "rouge"] as const);

export default async function Retours({ searchParams }: PageProps<"/retours">) {
  const { client } = await exigerAdministrateur();
  const [demande, boutique] = await Promise.all([searchParams, boutiqueChoisie()]);
  const [{ retours, defauts }, devises] = await Promise.all([lireRetours(client, boutique), lireDevises(client)]);
  // La base range ceux qui attendent en premier.
  const retour = retours.find(({ id }) => id === demande.id) ?? retours.at(0);
  const argent = argentDe(devises);
  const autres = retours.filter(({ id }) => id !== retour?.id);

  return (
    <div>
      <Actualiser />
      {!retour ? (
        <>
          <h1 className="text-2xl font-bold">Retours</h1>
          <p className="mt-4 text-muted-foreground">Aucun retour client pour l&apos;instant.</p>
        </>
      ) : (
        <>
          <LieuAriane nom={retour.point} />
          <div className="flex flex-wrap items-center justify-between gap-3">
            <h1 className="text-2xl font-bold">Retour {reference("R", retour.numero)}</h1>
            <Badge teinte={etat(retour)[1]}>{etat(retour)[0]}</Badge>
          </div>
          <section className={cn(CADRE, "mt-4 flex flex-wrap items-center gap-3 p-4")}>
            <Vignette photo={retour.photo} />
            <div className="mr-auto min-w-0">
              <p className="font-semibold break-words">{retour.nom}</p>
              <p className="text-sm text-muted-foreground">
                {retour.code} · Vente {reference("V", retour.vente_numero)}
              </p>
            </div>
            <div className="text-right text-sm">
              <p className="font-semibold">{retour.vendeur}</p>
              <p className="text-muted-foreground">{retour.point}</p>
            </div>
          </section>
          <Decision
            key={retour.id}
            retour={retour.id}
            vente={retour.vente}
            decision={retour.decision}
            note={
              retour.par_vendeur && retour.montant > 0
                ? `Le vendeur a remboursé le client avec l'argent des ventes. Le solde à reverser diminue de ${argent(retour.montant, retour.devise)}.`
                : "Le remboursement ne sort pas de la caisse du vendeur. Son solde à reverser ne change pas."
            }
          >
            <section className={cn(CADRE, "grid content-start gap-3 p-4 text-sm")}>
              <h2 className="text-base font-bold">Déclaration du vendeur</h2>
              <p className="flex justify-between gap-3">
                <span className="text-muted-foreground">Motif</span>
                <span className="min-w-0 text-right font-semibold break-words">{retour.motif}</span>
              </p>
              {retour.commentaire && <p className="rounded-lg bg-muted p-3 break-words">« {retour.commentaire} »</p>}
              <p className="flex justify-between gap-3 border-b pb-3">
                <span className="text-muted-foreground">Remboursé par</span>
                <span className="font-semibold">{retour.par_vendeur ? "Vendeur" : "Responsable"}</span>
              </p>
              <p className="flex justify-between gap-3">
                <span className="text-muted-foreground">Montant remboursé</span>
                <span className="font-semibold">{argent(retour.montant, retour.devise)}</span>
              </p>
              {retour.avec_photo && (
                <a href={`/retours/${retour.id}/photo`} target="_blank" className="underline underline-offset-4">
                  Voir la photo
                </a>
              )}
              <p className="text-xs text-muted-foreground">Déclaré le {ecrireDate(retour.le)}</p>
            </section>
          </Decision>
        </>
      )}

      {autres.length > 0 && (
        <details className="mt-4">
          <summary className="cursor-pointer text-sm font-semibold text-accent-foreground">Autres retours</summary>
          <ul className={cn(CADRE, "mt-2 divide-y px-4 text-sm")}>
            {autres.map((autre) => (
              <li key={autre.id} className="flex flex-wrap items-center justify-between gap-2 py-2">
                <Link href={`/retours?id=${autre.id}`} className="min-w-0 break-words underline-offset-4 hover:underline">
                  <span className="font-semibold">{reference("R", autre.numero)}</span> · {autre.nom} · {autre.vendeur}
                </Link>
                <Badge teinte={etat(autre)[1]}>{etat(autre)[0]}</Badge>
              </li>
            ))}
          </ul>
        </details>
      )}

      {defauts.length > 0 && (
        <details className="mt-4">
          <summary className="cursor-pointer text-sm font-semibold text-accent-foreground">
            Produits défectueux déclarés
          </summary>
          <ul className={cn(CADRE, "mt-2 divide-y px-4 text-sm")}>
            {defauts.map(({ id, nom, code, quantite, point, vendeur, le, commentaire }) => (
              <li key={id} className="py-2 break-words">
                <p>
                  <span className="font-semibold">{nom}</span> · {code ?? `Quantité : ${quantite}`}
                </p>
                <p className="text-muted-foreground">
                  {point}, {vendeur}, {ecrireDate(le)}
                </p>
                <p>{commentaire}</p>
                <a href={`/photos/defauts/${id}`} target="_blank" className="underline underline-offset-4">
                  Voir la photo
                </a>
              </li>
            ))}
          </ul>
        </details>
      )}
    </div>
  );
}
