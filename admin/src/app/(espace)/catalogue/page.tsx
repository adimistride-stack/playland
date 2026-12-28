import type { Metadata } from "next";
import { ImageIcon } from "lucide-react";
import Form from "next/form";
import Image from "next/image";
import Link from "next/link";
import { Button, buttonVariants } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { chercher, lireCategories, lireModeles, rangerCategories, SUIVIS } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { ecrireMontant, lirePrixActuels } from "@/lib/prix";
import { cn } from "cn";
import { Panneau } from "../panneau";

export const metadata: Metadata = { title: "Catalogue" };

export default async function Catalogue({ searchParams }: PageProps<"/catalogue">) {
  const { client } = await exigerAdministrateur();
  const { q } = await searchParams;
  const recherche = typeof q === "string" ? q : "";
  const [modeles, categories, prix, devises] = await Promise.all([
    lireModeles(client),
    lireCategories(client),
    lirePrixActuels(client),
    lireDevises(client),
  ]);
  const montants = new Map(prix.map((actuel) => [actuel.modele, ecrireMontant(actuel.montant, actuel.devise, devises)]));
  const libelles = new Map(rangerCategories(categories).map(({ id, libelle }) => [id, libelle]));
  const trouves = chercher(modeles, recherche);
  return (
    <>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">Catalogue</h1>
        <div className="flex w-full flex-wrap gap-3 sm:w-auto">
          <Link href="/catalogue/categories" className={cn(buttonVariants({ variant: "outline" }), "h-12 flex-auto px-4")}>
            Catégories
          </Link>
          <Link href="/catalogue/nouveau" className={cn(buttonVariants(), "h-12 flex-auto px-4")}>
            Nouveau modèle
          </Link>
        </div>
      </div>
      {modeles.length === 0 ? (
        <Panneau className="mt-4">
          <p className="text-muted-foreground">Aucun modèle pour l&apos;instant.</p>
        </Panneau>
      ) : (
        <Panneau className="mt-4">
          <Form action="/catalogue" role="search" className="flex gap-3">
            <Input
              // La clé vide le champ quand la recherche est effacée.
              key={recherche}
              type="search"
              name="q"
              defaultValue={recherche}
              aria-label="Marque, nom ou code-barres"
              placeholder="Marque, nom ou code-barres"
              className="h-12 text-base md:text-base"
            />
            <Button type="submit" variant="outline" className="h-12 px-4">
              Chercher
            </Button>
          </Form>
          {trouves.length === 0 ? (
            <p className="mt-6">
              Aucun modèle ne correspond à « {recherche} ».{" "}
              <Link href="/catalogue" className="font-semibold underline underline-offset-4">
                Voir tout le catalogue
              </Link>
            </p>
          ) : (
            <ul className="mt-4 divide-y border-t">
              {trouves.map(({ id, marque, nom, categorie, suivi, photo }) => (
                <li key={id}>
                  <Link
                    href={`/catalogue/${id}`}
                    className="flex items-center gap-4 py-3 outline-none hover:bg-muted focus-visible:ring-3 focus-visible:ring-ring/50"
                  >
                    {photo ? (
                      <Image
                        src={`/photos/${photo}`}
                        alt=""
                        width={56}
                        height={56}
                        unoptimized
                        className="size-14 shrink-0 rounded-lg border bg-white object-contain"
                      />
                    ) : (
                      <span className="flex size-14 shrink-0 items-center justify-center rounded-lg border bg-muted">
                        <ImageIcon aria-hidden className="size-5 text-muted-foreground" />
                      </span>
                    )}
                    <span className="grid min-w-0 flex-1 items-center gap-x-6 @2xl:grid-cols-2">
                      <span className="block font-semibold break-words">
                        {marque} {nom}
                      </span>
                      <span className="block text-sm break-words text-muted-foreground @2xl:text-base">{libelles.get(categorie)}</span>
                    </span>
                    <span className="shrink-0 text-right">
                      <span className="block font-semibold">{montants.get(id) ?? "Prix à fixer"}</span>
                      <span className="block text-sm text-muted-foreground">
                        {SUIVIS.find(({ code }) => code === suivi)?.nom}
                      </span>
                    </span>
                  </Link>
                </li>
              ))}
            </ul>
          )}
        </Panneau>
      )}
    </>
  );
}
