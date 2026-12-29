import type { Metadata } from "next";
import { CorpsPagine } from "../pagination";
import Link from "next/link";
import { buttonVariants } from "@/components/ui/button";
import { boutiqueChoisie } from "@/lib/boutique";
import { exigerAdministrateur } from "@/lib/compte";
import { ecrireJour, lireEnvois, STATUTS } from "@/lib/envois";
import { cn } from "cn";
import { CADRE, EN_TETE_TABLE } from "../panneau";

export const metadata: Metadata = { title: "Envois" };

export default async function Envois() {
  const { client } = await exigerAdministrateur();
  const [tous, choisie] = await Promise.all([lireEnvois(client), boutiqueChoisie()]);
  const envois = choisie ? tous.filter((envoi) => envoi.point_de_vente === choisie) : tous;
  return (
    <>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">Envois</h1>
        <Link href="/envois/nouveau" className={cn(buttonVariants(), "h-10 md:h-9 w-full px-4 sm:w-auto")}>
          Préparer un envoi
        </Link>
      </div>
      <div className="mt-4">
        {envois.length === 0 ? (
          <p className="text-muted-foreground">Aucun envoi pour l&apos;instant.</p>
        ) : (
          <div className={`overflow-x-auto ${CADRE}`}>
            <table className="w-full text-sm">
              <thead className={EN_TETE_TABLE}>
                <tr>
                  <th scope="col" className="px-4 py-2.5 font-semibold">Envoi</th>
                  <th scope="col" className="px-3 py-2.5 font-semibold max-sm:hidden">Destination</th>
                  <th scope="col" className="px-3 py-2.5 font-semibold max-md:hidden">Date</th>
                  <th scope="col" className="px-3 py-2.5 text-right font-semibold">Pièces</th>
                  <th scope="col" className="px-4 py-2.5 font-semibold">État</th>
                </tr>
              </thead>
              <CorpsPagine className="divide-y">
                {envois.map(({ id, reference, date_envoi, statut, point, origine, lignes }) => (
                  <tr key={id} className="relative hover:bg-muted/60">
                    <td className="px-4 py-3">
                      <Link
                        href={`/envois/${id}`}
                        className="font-semibold outline-none after:absolute after:inset-0 focus-visible:after:ring-3 focus-visible:after:ring-ring/50"
                      >
                        {reference}
                      </Link>
                    </td>
                    <td className="px-3 break-words max-sm:hidden">
                      {origine ? `${origine.nom} vers ${point.nom}` : point.nom}
                    </td>
                    <td className="px-3 whitespace-nowrap text-muted-foreground max-md:hidden">{ecrireJour(date_envoi)}</td>
                    <td className="px-3 text-right">{lignes.reduce((total, { quantite }) => total + quantite, 0)}</td>
                    <td className="px-4 font-semibold">{STATUTS[statut]}</td>
                  </tr>
                ))}
              </CorpsPagine>
            </table>
          </div>
        )}
      </div>
    </>
  );
}
