import type { Metadata } from "next";
import { CorpsPagine } from "../pagination";
import Link from "next/link";
import { boutiqueChoisie, reference } from "@/lib/boutique";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { ecrireDate, ecrireMontant } from "@/lib/prix";
import { lireVentes, lireVentesRefusees, PAIEMENTS, VENTES_MAX } from "@/lib/ventes";
import { Badge, CADRE, EN_TETE_TABLE, type Teinte } from "../panneau";

export const metadata: Metadata = { title: "Ventes" };

export default async function Ventes() {
  const { client } = await exigerAdministrateur();
  const boutique = await boutiqueChoisie();
  const [ventes, toutesRefusees, devises] = await Promise.all([
    lireVentes(client, boutique),
    lireVentesRefusees(client),
    lireDevises(client),
  ]);
  const refusees = boutique ? toutesRefusees.filter(({ point_id }) => point_id === boutique) : toutesRefusees;
  return (
    <>
      <h1 className="text-2xl font-bold">Ventes</h1>
      {refusees.length > 0 && (
        <p className="mt-2 text-sm font-semibold">
          <Link href="/historique" className="text-destructive underline underline-offset-4">
            {refusees.length > 1 ? `${refusees.length} ventes refusées` : "1 vente refusée"} à vérifier dans
            l&apos;historique
          </Link>
        </p>
      )}
      {ventes.length === 0 ? (
        <p className="mt-4 text-muted-foreground">Aucune vente pour l&apos;instant.</p>
      ) : (
        <div className={`mt-4 overflow-x-auto ${CADRE}`}>
          <table className="w-full text-sm">
            <thead className={EN_TETE_TABLE}>
              <tr>
                <th scope="col" className="px-4 py-2.5 font-semibold">Vente</th>
                <th scope="col" className="px-3 py-2.5 font-semibold max-md:hidden">Date</th>
                <th scope="col" className="px-3 py-2.5 font-semibold max-lg:hidden">Boutique · Vendeur</th>
                <th scope="col" className="px-3 py-2.5 font-semibold max-xl:hidden">Paiement</th>
                <th scope="col" className="px-3 py-2.5 text-right font-semibold">Montant</th>
                <th scope="col" className="px-3 py-2.5 text-right font-semibold max-sm:hidden">Bénéfice</th>
                <th scope="col" className="px-4 py-2.5 font-semibold">État</th>
              </tr>
            </thead>
            <CorpsPagine className="divide-y">
              {ventes.map(({ id, numero, devise, vendue_le, point, vendeur, lignes, paiement, annulee_le }) => {
                const gardees = lignes.filter(({ retour }) => !retour);
                const montant = gardees.reduce((n, l) => n + l.prix * l.quantite, 0);
                const benefices = gardees.flatMap(({ cout }) => (cout ? [cout] : []));
                const [teinte, etat] = etatListe(annulee_le, lignes);
                return (
                  <tr key={id} className="relative hover:bg-muted/60">
                    <td className="px-4 py-2.5">
                      <Link
                        href={`/ventes/${id}`}
                        className="font-semibold outline-none after:absolute after:inset-0 focus-visible:after:ring-3 focus-visible:after:ring-ring/50"
                      >
                        {reference("V", numero)}
                      </Link>
                      <span className="block break-words text-muted-foreground">
                        {lignes[0]?.modele.nom}
                        {lignes.length > 1 && ` + ${lignes.length - 1}`}
                      </span>
                    </td>
                    <td className="px-3 whitespace-nowrap text-muted-foreground max-md:hidden">{ecrireDate(vendue_le)}</td>
                    <td className="px-3 text-muted-foreground max-lg:hidden">
                      {point.nom} · {vendeur.nom}
                    </td>
                    <td className="px-3 text-muted-foreground max-xl:hidden">{paiement ? PAIEMENTS[paiement] : "-"}</td>
                    <td className="px-3 text-right font-semibold whitespace-nowrap">
                      {ecrireMontant(montant, devise, devises)}
                    </td>
                    <td className="px-3 text-right whitespace-nowrap text-muted-foreground max-sm:hidden">
                      {!annulee_le && benefices.length > 0 && benefices.length === gardees.length
                        ? ecrireMontant(
                            benefices.reduce((n, c) => n + c.benefice, 0),
                            benefices[0].devise,
                            devises,
                          )
                        : "-"}
                    </td>
                    <td className="px-4">
                      <Badge teinte={teinte}>{etat}</Badge>
                    </td>
                  </tr>
                );
              })}
            </CorpsPagine>
          </table>
        </div>
      )}
      {ventes.length === VENTES_MAX && (
        <p className="mt-3 text-sm text-muted-foreground">Les {VENTES_MAX} dernières ventes.</p>
      )}
    </>
  );
}

/** Ce que la ligne dit en un mot ; le détail de la vente dit le reste. */
function etatListe(
  annulee: string | null,
  lignes: { prix_affiche: number | null; decision: string | null; retour?: unknown }[],
): [Teinte, string] {
  if (annulee) return ["rouge", "Annulée"];
  if (lignes.some(({ retour }) => retour)) return ["ardoise", "Retour"];
  const negociees = lignes.filter(({ prix_affiche }) => prix_affiche !== null);
  if (negociees.some(({ decision }) => decision === null)) return ["orange", "Prix à confirmer"];
  if (negociees.some(({ decision }) => decision === "conteste")) return ["rouge", "Prix contesté"];
  return ["vert", "Validée"];
}
