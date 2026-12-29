import { cn } from "cn";
import { ListFilter, Search } from "lucide-react";
import type { Metadata } from "next";
import Form from "next/form";
import Link from "next/link";
import { Button, buttonVariants } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { boutiqueChoisie, reference } from "@/lib/boutique";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { ETATS, GENRES, heure, lireFiltres, lireHistorique } from "@/lib/historique";
import { lireVentesRefusees } from "@/lib/ventes";
import { Liste, Texte } from "../champs";
import { Filtre } from "../choix";
import { argentDe, Exporter, Note } from "../inventaires/chiffres";
import { Badge, BOUTON_PAGE, CADRE, EN_TETE_TABLE } from "../panneau";
import { Actualiser } from "../stock/actualiser";
import { DecisionRefusee } from "./decision";

export const metadata: Metadata = { title: "Historique" };

/** Ce qui se voit d'abord, pour que les ventes à régler restent sous les yeux. */
const PREMIERES = 8;
const CHAMP = "grid gap-1.5 text-sm";
const VALEUR = "rounded-lg border bg-card px-3 py-2 break-words";

export default async function Historique({ searchParams }: PageProps<"/historique">) {
  const { client } = await exigerAdministrateur();
  const demande = await searchParams;
  const lire = (nom: string) => (typeof demande[nom] === "string" ? (demande[nom] as string) : "");
  const filtres = lireFiltres(lire);
  const boutique = await boutiqueChoisie();
  const [operations, refusees, devises] = await Promise.all([
    lireHistorique(client, boutique, filtres),
    lireVentesRefusees(client),
    lireDevises(client),
  ]);
  const argent = argentDe(devises);
  const aRegler = boutique ? refusees.filter(({ point_id }) => point_id === boutique) : refusees;
  const { genre, etat, debut, fin, recherche } = filtres;
  const adresse = new URLSearchParams(
    Object.entries({ genre, etat, debut, fin, q: recherche }).filter(([, valeur]) => valeur),
  );
  const tout = lire("tout") === "1";
  const filtrage = lire("filtres") ? lire("filtres") === "1" : Boolean(etat || debut || fin);
  const visibles = tout ? operations : operations.slice(0, PREMIERES);

  return (
    <div>
      <Actualiser />
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="mr-auto text-2xl font-bold">Historique des opérations</h1>
        <Link
          href={`/historique?${new URLSearchParams([...adresse, ["filtres", filtrage ? "0" : "1"]])}`}
          scroll={false}
          aria-expanded={filtrage}
          className={cn(buttonVariants({ variant: "outline" }), BOUTON_PAGE)}
        >
          <ListFilter aria-hidden />
          Filtres
        </Link>
        <Exporter href={`/historique/export?${adresse}`} />
      </div>

      {filtrage && (
        <Form action="/historique" className={cn(CADRE, "mt-4 flex flex-wrap items-end justify-end gap-3 p-4")}>
          <input type="hidden" name="genre" value={genre} />
          <input type="hidden" name="q" value={recherche} />
          <Liste
            nom="etat"
            libelle="État"
            vide="Tous les états"
            valeur={etat}
            choix={Object.entries(ETATS).map(([code, [nom]]) => ({ code, nom }))}
          />
          <Texte nom="debut" libelle="Du" type="date" valeur={debut} required={false} />
          <Texte nom="fin" libelle="Au" type="date" valeur={fin} required={false} />
          <Button type="submit" variant="outline" className={BOUTON_PAGE}>
            Appliquer
          </Button>
        </Form>
      )}

      <section className={cn(CADRE, "mt-4 overflow-hidden")}>
        <div className="flex flex-wrap gap-3 p-4">
          <Form action="/historique" role="search" className="relative min-w-0 flex-1 basis-64">
            {Object.entries({ genre, etat, debut, fin }).map(([nom, valeur]) =>
              valeur ? <input key={nom} type="hidden" name={nom} value={valeur} /> : null,
            )}
            <Search aria-hidden className="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground" />
            <Input
              key={recherche}
              name="q"
              type="search"
              aria-label="Référence, vendeur, opération"
              placeholder="Référence, vendeur, opération"
              defaultValue={recherche}
              maxLength={80}
              className="h-10 pl-9 text-base md:h-9 md:text-sm"
            />
          </Form>
          <Filtre
            nom="genre"
            libelle="Type d'opération"
            valeur={genre}
            choix={[{ code: "", nom: "Toutes les opérations" }, ...Object.entries(GENRES).map(([code, nom]) => ({ code, nom }))]}
          />
        </div>
        {operations.length === 0 ? (
          <p className="border-t p-4 text-sm">Aucune opération trouvée.</p>
        ) : (
          <table className="w-full text-sm">
            <thead className={cn(EN_TETE_TABLE, "border-y max-md:sr-only")}>
              <tr>
                {["Opération", "Auteur", "Téléphone", "Serveur", "État"].map((titre) => (
                  <th key={titre} className="px-4 py-2 font-semibold">
                    {titre}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody className="divide-y">
              {visibles.map((o) => {
                const [nom, teinte] = ETATS[o.etat];
                return (
                  <tr key={o.id} className="max-md:grid max-md:grid-cols-2 max-md:py-2">
                    <td className="px-4 py-3 max-md:py-1">
                      <p className="font-semibold break-words">{o.libelle}</p>
                      <p className="text-muted-foreground break-words">
                        {o.montant !== null && o.devise ? argent(o.montant, o.devise) : o.detail}
                      </p>
                    </td>
                    <td className="px-4 py-3 max-md:py-1 max-md:text-right">{o.auteur}</td>
                    <td className="px-4 py-3 max-md:py-1">
                      <span className="text-xs text-muted-foreground md:hidden">Téléphone </span>
                      {heure(o.faite_le)}
                    </td>
                    <td className="px-4 py-3 max-md:py-1 max-md:text-right">
                      <span className="text-xs text-muted-foreground md:hidden">Serveur </span>
                      {heure(o.recue_le)}
                    </td>
                    <td className="px-4 py-3 max-md:col-span-2 max-md:py-1">
                      <Badge teinte={teinte}>{nom}</Badge>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        )}
        {operations.length > PREMIERES && (
          <Link
            href={`/historique?${new URLSearchParams([...adresse, ["tout", tout ? "0" : "1"]])}`}
            scroll={false}
            className="block border-t p-3 text-center text-sm font-semibold text-accent-foreground"
          >
            {tout ? "Voir moins" : "Voir plus d'opérations"}
          </Link>
        )}
      </section>

      {aRegler.map(({ id, numero, refus, montant, devise, vendeur, conflits }) => {
        const conflit = conflits.at(0);
        const nom = numero === null ? "Vente" : reference("V", numero);
        const somme = devise && montant > 0 ? argent(montant, devise) : null;
        return (
          <section key={id} className={cn(CADRE, "mt-4 grid gap-4 p-4")}>
            <h2 className="font-bold break-words">
              {conflit ? `Double vente du téléphone ${conflit.code}` : `Vente ${nom} refusée`}
            </h2>
            <Note teinte="orange">
              {conflit
                ? "La première vente a été conservée. La seconde reste en attente pour vérifier si des fonds ont été encaissés."
                : `${refus} Vérifiez avec ${vendeur} si le client a payé.`}
            </Note>
            <div className="grid gap-3 md:grid-cols-2">
              {conflit && (
                <div className={CHAMP}>
                  <p className="font-semibold">Vente retenue</p>
                  <p className={VALEUR}>
                    {reference("V", conflit.numero)}
                    {devise && ` · ${argent(conflit.montant, devise)}`}
                  </p>
                </div>
              )}
              <div className={CHAMP}>
                <p className="font-semibold">Vente à vérifier</p>
                <p className={VALEUR}>
                  {nom}
                  {somme && ` · ${somme}`}
                </p>
              </div>
            </div>
            <DecisionRefusee vente={id} conflits={conflits} />
          </section>
        );
      })}
    </div>
  );
}
