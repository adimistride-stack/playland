import { Calendar, ChartColumn, ChevronRight, ClipboardList, Package, PackageSearch, Plus, ShoppingBag, Tag, TrendingDown, TrendingUp, TriangleAlert, Undo2, Wallet, type LucideIcon } from "lucide-react";
import type { Metadata } from "next";
import Link from "next/link";
import { buttonVariants } from "@/components/ui/button";
import { cn } from "cn";
import { boutiqueChoisie, reference } from "@/lib/boutique";
import { lirePertes } from "@/lib/cas";
import { exigerAdministrateur } from "@/lib/compte";
import { analyser, argent, aujourdhui, evolution, ilYA, nbVentes, retracerStock, totaliser } from "@/lib/pilotage";
import { lireDernieresVentes, lireTaches, type Tache } from "@/lib/pilotage-accueil";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { listerVendeurs } from "@/lib/vendeurs";
import { Filtre } from "./choix";
import { BLEU, graduations, Trace, VERT } from "./courbes";
import { Badge, CADRE, CASE, EN_TETE_TABLE, Panneau, Pastille, TEINTES, Vignette, type Teinte } from "./panneau";
import { Actualiser } from "./stock/actualiser";

export const metadata: Metadata = { title: "Tableau de bord" };

const DUREES = [7, 30, 90];
const POURCENT = new Intl.NumberFormat("fr-FR", { style: "percent", maximumFractionDigits: 1, signDisplay: "exceptZero" });
const HEURE = new Intl.DateTimeFormat("fr-FR", { hour: "2-digit", minute: "2-digit", timeZone: "Europe/Paris" });
const COURT = new Intl.DateTimeFormat("fr-FR", { day: "numeric", month: "short", timeZone: "Europe/Paris" });
const NOMBRE = new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 0 });

const TACHES: Record<Tache["cle"], { Icone: LucideIcon; teinte: Teinte }> = {
  prix: { Icone: Tag, teinte: "orange" },
  versements: { Icone: Wallet, teinte: "bleu" },
  receptions: { Icone: PackageSearch, teinte: "rouge" },
  stock: { Icone: TriangleAlert, teinte: "ambre" },
  refusees: { Icone: TriangleAlert, teinte: "rouge" },
  retours: { Icone: Undo2, teinte: "ardoise" },
  inventaires: { Icone: ClipboardList, teinte: "ardoise" },
};

export default async function TableauDeBord({ searchParams }: PageProps<"/">) {
  const { client } = await exigerAdministrateur();
  const demande = (await searchParams).periode;
  const jours = DUREES.find((d) => `${d}j` === demande) ?? 30;
  const jour = aujourdhui();
  const debut = ilYA(jour, jours - 1);
  const [choisie, points] = await Promise.all([boutiqueChoisie(), lirePointsDeVente(client)]);
  const boutique = points.find(({ id }) => id === choisie) ?? null;
  const [taches, dernieres, analyse, { stock }, vendeurs] = await Promise.all([
    lireTaches(client, boutique, jour),
    lireDernieresVentes(client, boutique?.id ?? null),
    analyser(client, ilYA(debut, jours), jour),
    lirePertes(client, debut, jour),
    listerVendeurs(client),
  ]);
  const ecrire = (montant: number) => argent(montant, analyse.devise);
  const ici = <T extends { point: string }>(liste: T[]) => liste.filter((l) => !boutique || l.point === boutique.id);

  // La période montrée, et celle d'avant de même durée pour la comparaison.
  const lignes = ici(analyse.lignes);
  const pertes = ici(analyse.pertes);
  const courantes = lignes.filter((l) => l.jour >= debut);
  const somme = (liste: { jour: string; cout: number }[], filtre: (jour: string) => boolean) =>
    liste.reduce((total, l) => (filtre(l.jour) ? total + l.cout : total), 0);
  const bilan = (liste: typeof lignes, perdu: number) => {
    const totaux = totaliser(liste);
    return { ca: totaux.ca, net: totaux.benefice - perdu, ventes: nbVentes(liste) };
  };
  const actuel = bilan(courantes, somme(pertes, (j) => j >= debut));
  const avant = bilan(lignes.filter((l) => l.jour < debut), somme(pertes, (j) => j < debut));
  const courbe = evolution(courantes, debut, jour).map((point) => ({
    ...point,
    net: point.benefice - somme(pertes, (j) => (point.cle.length === 7 ? j.startsWith(point.cle) : j === point.cle)),
    ventes: nbVentes(courantes.filter((l) => l.jour.startsWith(point.cle))),
  }));

  const boutiques = ici(stock);
  const valeur = boutiques.reduce((total, s) => total + s.cout, 0);
  const pieces = boutiques.reduce((total, s) => total + s.pieces, 0);
  // Arrivé moins sorti, jour par jour : une vente sort au coût, soit son prix moins son bénéfice.
  const mouvements = [
    ...ici(analyse.arrivages),
    ...lignes.filter((l) => !l.sans_benefice && !l.sans_ca).map((l) => ({ jour: l.jour, cout: l.benefice - l.ca })),
    ...pertes.map((p) => ({ jour: p.jour, cout: -p.cout })),
  ];
  const serieStock = retracerStock(valeur, courbe.map((p) => (p.cle.length === 7 ? `${p.cle}-31` : p.cle)), mouvements);

  const chiffres = [
    { libelle: "Chiffre d'affaires", valeur: ecrire(actuel.ca), Icone: Wallet, teinte: "vert" as const, couleur: VERT, serie: courbe.map((p) => p.ca), ecart: [actuel.ca, avant.ca] },
    { libelle: "Bénéfice net", valeur: ecrire(actuel.net), Icone: ChartColumn, teinte: "bleu" as const, couleur: BLEU, serie: courbe.map((p) => p.net), ecart: [actuel.net, avant.net] },
    { libelle: "Ventes", valeur: NOMBRE.format(actuel.ventes), Icone: ShoppingBag, teinte: "orange" as const, couleur: "#f08a24", serie: courbe.map((p) => p.ventes), ecart: [actuel.ventes, avant.ventes] },
  ];
  const incomplet = courantes.some((l) => l.sans_benefice > 0 || l.sans_ca > 0);
  const axe = graduations(Math.max(0, ...courbe.flatMap((p) => [p.ca, p.net])));
  const dates = [0, 1, 2, 3, 4, 5].map((i) => courbe[Math.round((i * (courbe.length - 1)) / 5)]?.libelle);

  const etapes = [
    { chemin: "/vendeurs?boutique=1", libelle: "Créer la boutique", fait: points.length > 0 },
    { chemin: "/stock/ajouter", libelle: "Ajouter vos articles ou importer l'Excel", fait: stock.length > 0 },
    { chemin: "/vendeurs?nouveau=1", libelle: "Créer le compte du vendeur", fait: vendeurs.length > 0 },
    { chemin: "/ventes", libelle: "Le vendeur vend avec l'application", fait: dernieres.length > 0 || lignes.length > 0 },
  ];

  return (
    <>
      <Actualiser />
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="mr-auto text-2xl font-bold">Tableau de bord</h1>
        <Link href="/stock/ajouter" className={cn(buttonVariants(), "h-9 px-3")}>
          <Plus aria-hidden />
          Ajouter un article
        </Link>
        <Filtre
          nom="periode"
          libelle="Période"
          valeur={`${jours}j`}
          choix={DUREES.map((d) => ({ code: `${d}j`, nom: `${d} derniers jours` }))}
          Icone={<Calendar aria-hidden className="size-4" />}
        />
      </div>

      {!boutique && etapes.some(({ fait }) => !fait) && (
        <Panneau titre="Par où commencer" className="mt-4 border-primary">
          <ol className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
            {etapes.map(({ chemin, libelle, fait }, rang) => (
              <li key={chemin}>
                <Link href={chemin} className={CASE}>
                  <span className="block text-sm text-muted-foreground">
                    Étape {rang + 1}
                    {fait && ", faite"}
                  </span>
                  <span className="block font-semibold">{libelle}</span>
                </Link>
              </li>
            ))}
          </ol>
        </Panneau>
      )}

      <ul className="mt-4 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        {chiffres.map(({ libelle, valeur: ecrit, Icone, teinte, couleur, serie, ecart: [courant, passe] }) => {
          const variation = passe > 0 ? (courant - passe) / passe : null;
          const Sens = variation !== null && variation < 0 ? TrendingDown : TrendingUp;
          return (
            <li key={libelle} className={cn(CADRE, "p-4")}>
              <div className="flex items-center gap-2.5">
                <Pastille Icone={Icone} teinte={teinte} />
                <h2 className="text-sm text-muted-foreground">{libelle}</h2>
              </div>
              <p className="mt-2 text-2xl font-bold break-words">{ecrit}</p>
              <div className="mt-1 flex items-end justify-between gap-2">
                {variation === null ? (
                  <span className="text-xs text-muted-foreground">Rien avant</span>
                ) : (
                  <span className={cn("flex items-center gap-1 rounded-md px-1.5 py-0.5 text-xs font-semibold", TEINTES[variation < 0 ? "rouge" : "vert"])}>
                    <Sens aria-hidden className="size-3.5" />
                    {POURCENT.format(variation)}
                  </span>
                )}
                <Trace series={[{ valeurs: serie, couleur }]} className="h-7 w-24" />
              </div>
            </li>
          );
        })}
        <li className={cn(CADRE, "p-4")}>
          <div className="flex items-center gap-2.5">
            <Pastille Icone={Package} teinte="ardoise" />
            <h2 className="text-sm text-muted-foreground">Valeur du stock</h2>
          </div>
          <p className="mt-2 text-2xl font-bold break-words">{ecrire(valeur)}</p>
          <div className="mt-1 flex items-end justify-between gap-2">
            <span className="text-xs text-muted-foreground">
              {NOMBRE.format(pieces)} article{pieces > 1 && "s"}
            </span>
            <Trace series={[{ valeurs: serieStock, couleur: "#6673d9" }]} ajuste className="h-7 w-24" />
          </div>
        </li>
      </ul>
      {incomplet && (
        <Link href="/parametres" className="mt-2 block text-sm underline underline-offset-4">
          Chiffres incomplets : un taux ou un coût manque
        </Link>
      )}

      <div className="mt-4 grid gap-4 xl:grid-cols-[minmax(0,2fr)_minmax(0,1fr)]">
        <section className={cn(CADRE, "flex flex-col p-5")}>
          <div className="flex flex-wrap items-center gap-x-4 gap-y-1">
            <h2 className="mr-auto text-base font-bold">Évolution des ventes</h2>
            {[["Chiffre d'affaires", VERT], ["Bénéfice net", BLEU]].map(([nom, couleur]) => (
              <span key={nom} className="flex items-center gap-1.5 text-xs text-muted-foreground">
                <span aria-hidden className="size-2 rounded-full" style={{ background: couleur }} />
                {nom}
              </span>
            ))}
          </div>
          <div className="mt-4 flex min-h-40 flex-1 gap-3 text-xs text-muted-foreground">
            <div className="flex flex-col justify-between text-right whitespace-nowrap">
              {axe.map((v) => (
                <span key={v} className="-my-2">
                  {ecrire(v)}
                </span>
              ))}
            </div>
            <div className="relative min-w-0 flex-1">
              <div aria-hidden className="absolute inset-0 flex flex-col justify-between">
                {axe.map((v) => (
                  <span key={v} className="border-t border-dashed" />
                ))}
              </div>
              <Trace
                series={[
                  { valeurs: courbe.map((p) => p.ca), couleur: VERT },
                  { valeurs: courbe.map((p) => p.net), couleur: BLEU },
                ]}
                plafond={axe[0]}
                className="absolute inset-0 size-full"
              />
            </div>
          </div>
          <p className="mt-2 flex justify-between gap-2 pl-14 text-xs whitespace-nowrap text-muted-foreground">
            {dates.map((date, i) => (
              <span key={i} className={cn(i % 5 !== 0 && "max-sm:hidden")}>
                {date}
              </span>
            ))}
          </p>
        </section>
        <section className={cn(CADRE, "p-5")}>
          <h2 className="flex items-center justify-between text-base font-bold">
            À traiter
            <span className="rounded-full bg-muted px-2.5 py-0.5 text-xs">{taches.reduce((n, t) => n + t.nombre, 0)}</span>
          </h2>
          {taches.length === 0 ? (
            <p className="mt-3 text-sm text-muted-foreground">Rien à traiter.</p>
          ) : (
            <ul className="mt-2 divide-y">
              {taches.map(({ cle, chemin, libelle, nombre }) => (
                <li key={cle}>
                  <Link href={chemin} className="flex items-center gap-3 py-2.5 text-sm font-semibold hover:bg-muted">
                    <Pastille {...TACHES[cle]} />
                    <span className="mr-auto">{libelle}</span>
                    <Badge teinte={TACHES[cle].teinte}>{nombre}</Badge>
                    <ChevronRight aria-hidden className="size-4 text-muted-foreground" />
                  </Link>
                </li>
              ))}
            </ul>
          )}
        </section>
      </div>

      <section className={cn(CADRE, "mt-4 overflow-hidden")}>
        <div className="flex items-center justify-between gap-3 p-5">
          <h2 className="text-base font-bold">Dernières ventes</h2>
          <Link href="/ventes" className="text-sm font-semibold text-accent-foreground">
            Toutes les ventes
          </Link>
        </div>
        {dernieres.length === 0 ? (
          <p className="px-5 pb-5 text-sm">Aucune vente pour l&apos;instant.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm max-md:block">
              <thead className={cn(EN_TETE_TABLE, "max-md:hidden")}>
                <tr>
                  {["Produit", "Point de vente", "Vendeur", "Montant", "Statut", "Heure"].map((titre) => (
                    <th key={titre} className="px-5 py-2.5 font-semibold">
                      {titre}
                    </th>
                  ))}
                  <th aria-label="Ouvrir" />
                </tr>
              </thead>
              <tbody className="divide-y max-md:block max-md:border-t">
                {dernieres.map((vente) => {
                  const date = new Date(vente.vendue_le);
                  const [statut, teinte] = vente.etat;
                  return (
                    // Sur un téléphone, chaque vente s'empile au lieu de faire défiler le tableau.
                    <tr key={vente.id} className="relative max-md:flex max-md:flex-wrap max-md:items-center max-md:gap-x-3 max-md:px-5 max-md:py-3 max-md:*:p-0">
                      <td className="px-5 py-3 max-md:w-full">
                        <span className="flex items-center gap-3">
                          <Vignette photo={vente.photo} />
                          <span className="grid min-w-0">
                            <Link href={`/ventes/${vente.id}`} className="font-semibold after:absolute after:inset-0">
                              {vente.produit}
                            </Link>
                            <span className="text-xs text-muted-foreground">{reference("V", vente.numero)}</span>
                          </span>
                        </span>
                      </td>
                      <td className="px-5 py-3">{vente.point}</td>
                      <td className="px-5 py-3">{vente.vendeur}</td>
                      <td className="px-5 py-3 font-semibold whitespace-nowrap">{argent(vente.montant, vente.devise)}</td>
                      <td className="px-5 py-3">
                        <Badge teinte={teinte}>{statut}</Badge>
                      </td>
                      <td className="px-5 py-3 whitespace-nowrap">
                        {aujourdhui(date) === jour ? HEURE.format(date) : COURT.format(date)}
                      </td>
                      <td className="px-5 py-3 max-md:hidden">
                        <ChevronRight aria-hidden className="size-4 text-muted-foreground" />
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </>
  );
}
