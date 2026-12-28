import type { Metadata } from "next";
import Link from "next/link";
import { buttonVariants } from "@/components/ui/button";
import { exigerAdministrateur } from "@/lib/compte";
import { ecrireJour, lireEnvois, STATUTS } from "@/lib/envois";
import { cn } from "cn";
import { Panneau } from "../panneau";

export const metadata: Metadata = { title: "Envois" };

export default async function Envois() {
  const { client } = await exigerAdministrateur();
  const envois = await lireEnvois(client);
  return (
    <>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">Envois</h1>
        <Link href="/envois/nouveau" className={cn(buttonVariants(), "h-12 w-full px-4 sm:w-auto")}>
          Préparer un envoi
        </Link>
      </div>
      <Panneau className="mt-4">
        {envois.length === 0 ? (
          <p className="text-muted-foreground">Aucun envoi pour l&apos;instant.</p>
        ) : (
          <ul className="divide-y">
            {envois.map(({ id, reference, date_envoi, statut, point, lignes }) => (
              <li key={id} className="py-1 first:pt-0 last:pb-0">
                <Link
                  href={`/envois/${id}`}
                  className="grid grid-cols-2 items-center gap-x-6 rounded-lg p-2 outline-none hover:bg-muted focus-visible:ring-3 focus-visible:ring-ring/50 @2xl:grid-cols-4"
                >
                  <span className="font-semibold break-words">{reference}</span>
                  <span className="text-right break-words @2xl:text-left">
                    {point.nom}, {point.ville}
                  </span>
                  <span className="text-sm text-muted-foreground @2xl:text-base">
                    {ecrireJour(date_envoi)}, {lignes.reduce((total, { quantite }) => total + quantite, 0)} pièces
                  </span>
                  <span className="text-right text-sm font-semibold @2xl:text-base">{STATUTS[statut]}</span>
                </Link>
              </li>
            ))}
          </ul>
        )}
      </Panneau>
    </>
  );
}
