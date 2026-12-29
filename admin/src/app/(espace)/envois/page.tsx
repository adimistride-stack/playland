import type { Metadata } from "next";
import Link from "next/link";
import { buttonVariants } from "@/components/ui/button";
import { exigerAdministrateur } from "@/lib/compte";
import { ecrireJour, lireEnvois, STATUTS } from "@/lib/envois";
import { cn } from "cn";
import { Cartes, CASE } from "../panneau";

export const metadata: Metadata = { title: "Envois" };

export default async function Envois() {
  const { client } = await exigerAdministrateur();
  const envois = await lireEnvois(client);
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
          <Cartes>
            {envois.map(({ id, reference, date_envoi, statut, point, lignes }) => (
              <li key={id}>
                <Link href={`/envois/${id}`} className={CASE}>
                  <span className="block font-semibold break-words">{reference}</span>
                  <span className="block break-words">
                    {point.nom}, {point.ville}
                  </span>
                  <span className="block text-sm text-muted-foreground">
                    {ecrireJour(date_envoi)}, {lignes.reduce((total, { quantite }) => total + quantite, 0)} pièces
                  </span>
                  <span className="mt-1 block text-sm font-semibold">{STATUTS[statut]}</span>
                </Link>
              </li>
            ))}
          </Cartes>
        )}
      </div>
    </>
  );
}
