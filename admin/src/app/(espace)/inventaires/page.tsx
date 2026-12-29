import { cn } from "cn";
import { CorpsPagine } from "../pagination";
import { Boxes, ScanBarcode, TriangleAlert } from "lucide-react";
import type { Metadata } from "next";
import Link from "next/link";
import { boutiqueChoisie, reference } from "@/lib/boutique";
import { articles, choixEcart, DECISIONS, effet, etatInventaire, lireInventaires } from "@/lib/cas";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { ecrireDate } from "@/lib/prix";
import { LieuAriane } from "../entete";
import { Badge, CADRE, EN_TETE_TABLE, Vignette } from "../panneau";
import { Actualiser } from "../stock/actualiser";
import { argentDe, Chiffre, Exporter } from "./chiffres";
import { Decision } from "./decision";

export const metadata: Metadata = { title: "Inventaires" };

const signe = (nombre: number) => (nombre > 0 ? `+${nombre}` : String(nombre));

export default async function Inventaires({ searchParams }: PageProps<"/inventaires">) {
  const { client } = await exigerAdministrateur();
  const [demande, boutique] = await Promise.all([searchParams, boutiqueChoisie()]);
  const [inventaires, devises] = await Promise.all([lireInventaires(client, boutique), lireDevises(client)]);
  const ouvert = (i: (typeof inventaires)[number]) => i.lignes.some(({ decision }) => !decision);
  const inventaire =
    inventaires.find(({ id }) => id === demande.id) ?? inventaires.find(ouvert) ?? inventaires.at(0);

  if (!inventaire) {
    return (
      <>
        <Actualiser />
        <h1 className="text-2xl font-bold">Inventaires</h1>
        <p className="mt-4 text-muted-foreground">
          Aucun inventaire pour l&apos;instant. Le vendeur en fait un depuis son application.
        </p>
      </>
    );
  }

  const argent = argentDe(devises);
  const { id, numero, point, vendeur, le, attendus, comptes, lignes, modeles, devise, recomptage_le } = inventaire;
  const [statut, teinte] = etatInventaire(inventaire);
  const tous = demande.modeles === "tous";
  const aDecider = lignes.filter(({ decision }) => !decision);
  const traitees = lignes.filter(({ decision }) => decision);
  const rangees = tous
    ? modeles.map((m) => {
        const couts = lignes.filter((l) => l.modele === m.id && l.cout !== null);
        return { ...m, sous: m.description, cout: couts.length ? couts.reduce((t, l) => t + l.cout!, 0) : null };
      })
    : lignes.map((l) => ({
        ...l,
        nom: l.nom ?? "Code inconnu",
        sous: l.code ?? l.description ?? "",
      }));

  return (
    <div>
      <Actualiser />
      <LieuAriane nom={point} />
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="mr-auto text-2xl font-bold">Inventaire {reference("INV", numero)}</h1>
        <Badge teinte={teinte}>{statut}</Badge>
        <Exporter href={`/inventaires/export?id=${id}`} />
      </div>
      <p className="mt-1 text-sm text-muted-foreground">
        Compté par {vendeur}, {ecrireDate(le)}
      </p>

      <div className="mt-4 grid gap-4 md:grid-cols-3">
        <Chiffre libelle="Stock attendu" valeur={articles(attendus)} Icone={Boxes} teinte="bleu" />
        <Chiffre libelle="Stock compté" valeur={articles(comptes)} Icone={ScanBarcode} teinte="vert" />
        <Chiffre libelle="Écart" valeur={articles(comptes - attendus)} Icone={TriangleAlert} teinte="orange" />
      </div>

      <section className={cn(CADRE, "mt-4 overflow-hidden")}>
        <div className="flex flex-wrap items-center justify-between gap-2 p-4">
          <h2 className="font-bold">{tous ? "Modèles comptés" : "Articles en écart"}</h2>
          <Link
            href={tous ? `/inventaires?id=${id}` : `/inventaires?id=${id}&modeles=tous`}
            scroll={false}
            className="text-sm font-semibold text-accent-foreground"
          >
            {tous ? "Voir les écarts" : `Voir les ${modeles.length} modèles`}
          </Link>
        </div>
        {rangees.length === 0 ? (
          <p className="border-t p-4 text-sm">Aucun écart.</p>
        ) : (
          <table className="w-full text-sm">
            <thead className={cn(EN_TETE_TABLE, "border-y max-md:sr-only")}>
              <tr>
                {["Modèle", "Attendu", "Compté", "Écart", "Coût de l'écart"].map((titre) => (
                  <th key={titre} className="px-4 py-2 font-semibold">
                    {titre}
                  </th>
                ))}
              </tr>
            </thead>
            <CorpsPagine className="divide-y">
              {rangees.map((r) => (
                <tr key={r.id} className="max-md:grid max-md:grid-cols-4 max-md:py-2">
                  <td className="px-4 py-3 max-md:col-span-4 max-md:py-1">
                    <div className="flex items-center gap-3">
                      <Vignette photo={r.photo} />
                      <div className="min-w-0">
                        <p className="font-semibold break-words">{r.nom}</p>
                        <p className="text-muted-foreground break-words">{r.sous}</p>
                      </div>
                    </div>
                  </td>
                  <td className="px-4 py-3 max-md:py-1">
                    <span className="block text-xs text-muted-foreground md:hidden">Attendu</span>
                    {r.attendu}
                  </td>
                  <td className="px-4 py-3 max-md:py-1">
                    <span className="block text-xs text-muted-foreground md:hidden">Compté</span>
                    {r.compte}
                  </td>
                  <td className="px-4 py-3 max-md:py-1">
                    <span className="block text-xs text-muted-foreground md:hidden">Écart</span>
                    <Badge teinte={r.compte < r.attendu ? "rouge" : r.compte > r.attendu ? "orange" : "vert"}>
                      {signe(r.compte - r.attendu)}
                    </Badge>
                  </td>
                  <td className="px-4 py-3 md:whitespace-nowrap max-md:py-1">
                    <span className="block text-xs text-muted-foreground md:hidden">Coût de l&apos;écart</span>
                    {r.cout === null ? "" : argent(r.cout, devise)}
                  </td>
                </tr>
              ))}
            </CorpsPagine>
          </table>
        )}
      </section>

      {lignes.length > 0 && (
        <section className={cn(CADRE, "mt-4 grid gap-4 p-4")}>
          <h2 className="font-bold">Décision du responsable</h2>
          {recomptage_le && aDecider.length > 0 && (
            <p className="text-sm text-muted-foreground">Recomptage demandé le {ecrireDate(recomptage_le)}.</p>
          )}
          {aDecider.map((ecart, rang) => {
            const nomme = { ...ecart, nom: ecart.nom ?? "ce code" };
            return (
              <div key={ecart.id} className="grid gap-2">
                {aDecider.length > 1 && (
                  <h3 className="text-sm font-semibold break-words">
                    {nomme.nom}
                    {ecart.code && ` · ${ecart.code}`}
                  </h3>
                )}
                <Decision
                  inventaire={id}
                  ligne={ecart.id}
                  recomptage={rang === 0 && !recomptage_le}
                  choix={choixEcart(ecart).map(({ code, nom }) => ({
                    code,
                    nom,
                    effet: effet(nomme, code, (cout) => argent(cout, devise)),
                  }))}
                />
              </div>
            );
          })}
          {traitees.length > 0 && (
            <ul className="divide-y text-sm">
              {traitees.map((ecart) => (
                <li key={ecart.id} className="py-2 break-words">
                  <span className="font-semibold">{ecart.nom ?? "Code inconnu"}</span>
                  {ecart.code && ` · ${ecart.code}`} : {DECISIONS[ecart.decision!]}
                  {ecart.commentaire && `. ${ecart.commentaire}`}
                </li>
              ))}
            </ul>
          )}
        </section>
      )}

      {inventaires.length > 1 && (
        <details className="mt-4">
          <summary className="cursor-pointer text-sm font-semibold text-accent-foreground">Autres inventaires</summary>
          <ul className={cn(CADRE, "mt-2 divide-y px-4 text-sm")}>
            {inventaires
              .filter((autre) => autre.id !== id)
              .map((autre) => (
                <li key={autre.id} className="flex flex-wrap items-center justify-between gap-2 py-2">
                  <Link href={`/inventaires?id=${autre.id}`} className="underline-offset-4 hover:underline">
                    <span className="font-semibold">{reference("INV", autre.numero)}</span> · {autre.point} ·{" "}
                    {ecrireDate(autre.le)}
                  </Link>
                  <Badge teinte={etatInventaire(autre)[1]}>{etatInventaire(autre)[0]}</Badge>
                </li>
              ))}
          </ul>
        </details>
      )}
    </div>
  );
}
