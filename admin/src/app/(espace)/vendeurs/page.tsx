import { Plus } from "lucide-react";
import type { Metadata } from "next";
import Link from "next/link";
import { cn } from "cn";
import { Button } from "@/components/ui/button";
import { boutiqueChoisie } from "@/lib/boutique";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { nomDuPays, PAYS } from "@/lib/pays";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { listerVendeurs } from "@/lib/vendeurs";
import { BOUTON_PAGE, CADRE } from "../panneau";
import { Formulaire as NouvelleBoutique } from "../points-de-vente/formulaire";
import { Formulaire } from "./formulaire";
import { ComptesVendeurs } from "./liste";
import { Profil } from "./profil";
import { Supprimer } from "../suppression/bouton";

export const metadata: Metadata = { title: "Équipe et boutiques" };

export default async function Equipe({ searchParams }: PageProps<"/vendeurs">) {
  const { client } = await exigerAdministrateur();
  const demande = await searchParams;
  const [tous, points, devises, choisie] = await Promise.all([
    listerVendeurs(client),
    lirePointsDeVente(client),
    lireDevises(client),
    boutiqueChoisie(),
  ]);
  const vendeurs = tous.filter((v) => !choisie || v.point === choisie);
  const nouveau = demande.nouveau === "1";
  const choisi = nouveau ? undefined : (vendeurs.find(({ id }) => id === demande.vendeur) ?? vendeurs[0]);
  const choix = points.map(({ id, nom }) => ({ code: id, nom }));
  return (
    <>
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="mr-auto text-2xl font-bold">Équipe et boutiques</h1>
        <Button nativeButton={false} render={<Link href="?nouveau=1" scroll={false} />} className={BOUTON_PAGE}>
          <Plus aria-hidden />
          Nouveau vendeur
        </Button>
      </div>
      <div className="mt-4 grid items-start gap-4 xl:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]">
        {/* Sur un écran étroit, la fiche ou le formulaire passe devant la liste. */}
        <div className="grid min-w-0 gap-4 max-xl:order-2">
          <ComptesVendeurs vendeurs={vendeurs} choisi={choisi?.id} />
          <section className={cn(CADRE, "p-5")}>
            <div className="flex flex-wrap items-center justify-between gap-3">
              <h2 className="text-base font-bold">Points de vente</h2>
              <Link href="?boutique=1" scroll={false} className="text-sm font-semibold text-accent-foreground">
                + Ajouter une boutique
              </Link>
            </div>
            {(demande.boutique === "1" || points.length === 0) && (
              <div className="mt-4">
                <NouvelleBoutique
                  pays={PAYS}
                  devises={devises.map(({ code, libelle }) => ({ code, nom: `${libelle} (${code})` }))}
                />
              </div>
            )}
            <ul className="mt-3 divide-y text-sm">
              {points.map((p) => {
                const n = tous.filter((v) => v.actif && v.point === p.id).length;
                return (
                  <li key={p.id} title={`${p.ville}, ${nomDuPays(p.pays)}, ${p.devise}`} className="flex flex-wrap items-center justify-between gap-3 py-2">
                    <span className="mr-auto min-w-0 truncate text-muted-foreground">{p.nom}</span>
                    <span className="font-bold whitespace-nowrap">
                      {n} vendeur{n > 1 && "s"}
                    </span>
                    <Supprimer quoi="point_de_vente" id={p.id} nom={p.nom} />
                  </li>
                );
              })}
            </ul>
          </section>
        </div>
        <section className={cn(CADRE, "p-5")}>
          {nouveau || !choisi ? (
            <>
              <h2 className="mb-4 text-base font-bold">Nouveau vendeur</h2>
              {points.length === 0 ? <p className="text-sm">Ajoutez d&apos;abord une boutique.</p> : <Formulaire points={choix} />}
            </>
          ) : (
            <Profil key={choisi.id} vendeur={choisi} points={choix} />
          )}
        </section>
      </div>
    </>
  );
}
