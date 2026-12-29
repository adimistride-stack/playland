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
import { Cartes, CASE } from "../panneau";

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
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="mr-3 text-2xl font-bold">Catalogue</h1>
        <Form action="/catalogue" role="search" className="flex w-full gap-2 sm:w-96">
          <Input
            // La clé vide le champ quand la recherche est effacée.
            key={recherche}
            type="search"
            name="q"
            defaultValue={recherche}
            aria-label="Marque, nom ou code-barres"
            placeholder="Marque, nom ou code-barres"
            className="h-10 md:h-9 text-base md:text-sm"
          />
          <Button type="submit" variant="outline" className="h-10 md:h-9 px-4 md:justify-self-start">
            Chercher
          </Button>
        </Form>
        <div className="flex w-full flex-wrap gap-2 sm:ml-auto sm:w-auto">
          <Link href="/catalogue/categories" className={cn(buttonVariants({ variant: "outline" }), "h-10 md:h-9 flex-auto px-3")}>
            Catégories
          </Link>
          <Link href="/catalogue/nouveau" className={cn(buttonVariants(), "h-10 md:h-9 flex-auto px-3")}>
            Nouveau modèle
          </Link>
        </div>
      </div>
      <div className="mt-4">
        {modeles.length === 0 ? (
          <p className="text-muted-foreground">Aucun modèle pour l&apos;instant.</p>
        ) : trouves.length === 0 ? (
          <p>
            Aucun modèle ne correspond à « {recherche} ».{" "}
            <Link href="/catalogue" className="font-semibold underline underline-offset-4">
              Voir tout le catalogue
            </Link>
          </p>
        ) : (
          <Cartes>
            {trouves.map(({ id, marque, nom, categorie, suivi, photo }) => (
              <li key={id}>
                <Link href={`/catalogue/${id}`} className={cn(CASE, "flex gap-3")}>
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
                  <span className="min-w-0">
                    <span className="block font-semibold break-words">
                      {marque} {nom}
                    </span>
                    <span className="block text-sm break-words text-muted-foreground">{libelles.get(categorie)}</span>
                    <span className="mt-1 block">
                      <span className="font-semibold">{montants.get(id) ?? "Prix à fixer"}</span>
                      <span className="text-sm text-muted-foreground">
                        , {SUIVIS.find(({ code }) => code === suivi)?.nom.toLowerCase()}
                      </span>
                    </span>
                  </span>
                </Link>
              </li>
            ))}
          </Cartes>
        )}
      </div>
    </>
  );
}
