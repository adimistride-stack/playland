import type { Metadata } from "next";
import { CorpsPagine } from "../pagination";
import { ListFilter, Plus, Tag } from "lucide-react";
import Link from "next/link";
import { buttonVariants } from "@/components/ui/button";
import { chercher, filtrer, lireCategories, lireModeles, situerCategorie, SUIVIS } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import {
  convertirPrix,
  ecrireCodeDevise,
  ecrireJourCourt,
  ecrireMontant,
  lireDeviseReference,
  lirePrix,
  lirePrixActuels,
} from "@/lib/prix";
import { cn } from "cn";
import { Supprimer } from "../suppression/bouton";
import { BarreListe, CHOIX } from "./barre-liste";
import { Fiche } from "./fiche";
import { Vignette } from "./vignette";

export const metadata: Metadata = { title: "Catalogue" };

export default async function Catalogue({ searchParams }: PageProps<"/catalogue">) {
  const { client } = await exigerAdministrateur();
  const demande = await searchParams;
  const lire = (nom: string) => (typeof demande[nom] === "string" ? (demande[nom] as string) : "");
  const [recherche, categorie, suivi, sansPrix] = [lire("q"), lire("categorie"), lire("suivi"), lire("sans_prix")];
  const [modeles, categories, actuels, devises, reference] = await Promise.all([
    lireModeles(client),
    lireCategories(client),
    lirePrixActuels(client),
    lireDevises(client),
    lireDeviseReference(client),
  ]);
  const montants = new Map(actuels.map((a) => [a.modele, ecrireMontant(a.montant, a.devise, devises)]));
  const trouves = filtrer(chercher(modeles, recherche), categories, {
    categorie,
    suivi,
    sansPrix: sansPrix === "1",
    prix: new Set(montants.keys()),
  });
  const choisi = trouves.find(({ id }) => id === lire("modele")) ?? trouves.at(0);
  const principales = categories.filter(({ parent }) => !parent);
  const adresse = (id: string) => {
    const garde = Object.entries({ q: recherche, categorie, suivi, sans_prix: sansPrix }).filter(([, v]) => v);
    return `/catalogue?${new URLSearchParams([...garde, ["modele", id]])}`;
  };

  return (
    <>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-[1.625rem] leading-tight font-bold">Catalogue</h1>
        <div className="flex flex-wrap gap-2">
          <Link href="/catalogue/categories" className={cn(buttonVariants({ variant: "outline" }), "h-9 px-3")}>
            <Tag aria-hidden />
            Catégories
          </Link>
          <Link href="/catalogue/nouveau" className={cn(buttonVariants(), "h-9 px-3")}>
            <Plus aria-hidden />
            Nouveau modèle
          </Link>
        </div>
      </div>
      <div className="mt-4 grid items-start gap-4 xl:grid-cols-[minmax(0,1fr)_minmax(19rem,25.75rem)]">
        <section className="min-w-0 overflow-clip rounded-xl border bg-card shadow-xs">
          <BarreListe action="/catalogue" recherche={recherche} invite="Rechercher un modèle ou un code">
            <select
              key={categorie}
              name="categorie"
              defaultValue={categorie}
              aria-label="Catégorie"
              className={CHOIX}
            >
              <option value="">Toutes les catégories</option>
              {principales.map(({ id, nom }) => (
                <option key={id} value={id}>
                  {nom}
                </option>
              ))}
            </select>
            <details className="relative">
              <summary
                className={cn(buttonVariants({ variant: "outline" }), "h-9 cursor-pointer list-none px-3")}
              >
                <ListFilter aria-hidden />
                Filtres
              </summary>
              <div className="absolute right-0 z-10 mt-1 grid w-56 gap-3 rounded-lg border bg-card p-3 text-sm shadow-md">
                <label className="grid gap-1.5 font-medium">
                  Suivi
                  <select key={suivi} name="suivi" defaultValue={suivi} className={CHOIX}>
                    <option value="">Tous</option>
                    {SUIVIS.map(({ code, nom }) => (
                      <option key={code} value={code}>
                        {nom}
                      </option>
                    ))}
                  </select>
                </label>
                <label className="flex items-center gap-2">
                  <input
                    key={sansPrix}
                    type="checkbox"
                    name="sans_prix"
                    value="1"
                    defaultChecked={sansPrix === "1"}
                    className="size-4 accent-primary"
                  />
                  Prix à fixer seulement
                </label>
              </div>
            </details>
          </BarreListe>
          {trouves.length === 0 ? (
            <p className="border-t p-4">
              {modeles.length === 0 ? "Aucun modèle pour l'instant." : "Aucun modèle pour ce choix. "}
              {modeles.length > 0 && (
                <Link href="/catalogue" className="font-semibold underline underline-offset-4">
                  Voir tout le catalogue
                </Link>
              )}
            </p>
          ) : (
            <table className="w-full table-fixed text-left text-sm">
              <thead className="border-y bg-muted text-xs text-muted-foreground">
                <tr>
                  <th scope="col" className="px-4 py-2.5 font-semibold">
                    Modèle
                  </th>
                  <th scope="col" className="hidden w-[18%] px-2 py-2.5 font-semibold sm:table-cell">
                    Catégorie
                  </th>
                  <th scope="col" className="hidden w-[18%] px-2 py-2.5 font-semibold sm:table-cell">
                    Suivi
                  </th>
                  <th scope="col" className="w-[36%] px-4 py-2.5 font-semibold sm:w-[22%] sm:px-2">
                    Prix de vente
                  </th>
                  <th aria-label="Supprimer" className="w-14" />
                </tr>
              </thead>
              <CorpsPagine className="divide-y">
                {trouves.map((modele) => (
                  <tr key={modele.id} className="relative hover:bg-muted/60">
                    <td className="px-4 py-2">
                      <Link
                        href={adresse(modele.id)}
                        scroll={false}
                        aria-current={modele.id === choisi?.id ? "true" : undefined}
                        className="flex items-center gap-2.5 outline-none after:absolute after:inset-0 focus-visible:after:ring-3 focus-visible:after:ring-ring/50"
                      >
                        <Vignette photo={modele.photo} />
                        <span className="min-w-0">
                          <span className="block font-semibold break-words">{modele.nom}</span>
                          <span className="block text-xs break-words text-muted-foreground">{modele.description}</span>
                        </span>
                      </Link>
                    </td>
                    <td className="hidden px-2 break-words sm:table-cell">
                      {situerCategorie(categories, modele.categorie).principale?.nom}
                    </td>
                    <td className="hidden px-2 sm:table-cell">
                      <span
                        className={cn(
                          "rounded-full px-2.5 py-1 text-xs font-semibold",
                          modele.suivi === "unite"
                            ? "bg-accent text-accent-foreground"
                            : "bg-[#eaf3ff] text-[#286bce] dark:bg-[#15304f] dark:text-[#9cc3f5]",
                        )}
                      >
                        {modele.suivi === "unite" ? "Unité" : "Quantité"}
                      </span>
                    </td>
                    <td className="px-4 font-semibold sm:px-2">{montants.get(modele.id) ?? "Prix à fixer"}</td>
                    {/* Au-dessus du lien qui couvre la ligne. */}
                    <td className="relative z-[1] pr-3">
                      <Supprimer quoi="modele" id={modele.id} nom={modele.nom} reduit />
                    </td>
                  </tr>
                ))}
              </CorpsPagine>
            </table>
          )}
        </section>
        {choisi && (
          <FicheChoisie
            key={choisi.id}
            modele={choisi}
            categories={categories}
            devises={devises}
            reference={reference}
            client={client}
          />
        )}
      </div>
    </>
  );
}

async function FicheChoisie({
  modele,
  categories,
  devises,
  reference,
  client,
}: {
  modele: Awaited<ReturnType<typeof lireModeles>>[number];
  categories: Awaited<ReturnType<typeof lireCategories>>;
  devises: Awaited<ReturnType<typeof lireDevises>>;
  reference: string;
  client: Parameters<typeof lirePrix>[0];
}) {
  const [prix, convertis] = await Promise.all([lirePrix(client, modele.id), convertirPrix(client, modele.id)]);
  const actuel = prix.at(0);
  const { principale, sous } = situerCategorie(categories, modele.categorie);
  // Un premier prix se saisit dans la devise des boutiques.
  const devise = actuel?.devise ?? convertis.at(0)?.devise ?? (devises.some((d) => d.code === "XAF") ? "XAF" : reference);
  return (
    <div className="grid min-w-0 gap-3">
      <Fiche
        modele={modele}
        principale={principale?.id ?? ""}
        sous={sous?.id ?? ""}
        principales={categories.filter(({ parent }) => !parent).map(({ id, nom }) => ({ code: id, nom }))}
        sousCategories={categories.flatMap(({ id, nom, parent }) => (parent ? [{ code: id, nom, parent }] : []))}
        devises={devises.map(({ code }) => ({
          code,
          nom: code === "XOF" ? "FCFA (BCEAO)" : ecrireCodeDevise(code),
        }))}
        prix={actuel ? ecrireMontant(actuel.montant, actuel.devise, devises).replace(/\s[^\d\s]+$/, "") : ""}
        devise={devise}
        historique={prix.map(({ id, montant, devise: monnaie, debut, auteur }) => ({
          id,
          date: ecrireJourCourt(debut),
          montant: ecrireMontant(montant, monnaie, devises),
          auteur: auteur?.nom ?? "",
        }))}
        conversions={convertis.flatMap(({ devise: monnaie, montant }) =>
          montant === null ? [] : [ecrireMontant(montant, monnaie, devises)],
        )}
      />
      <Supprimer quoi="modele" id={modele.id} nom={modele.nom} />
    </div>
  );
}
