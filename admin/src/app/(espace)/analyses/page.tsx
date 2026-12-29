import { Calendar, ChartColumn, ChevronRight, FileSpreadsheet, FileText, Package, PackageSearch, TriangleAlert, Wallet } from "lucide-react";
import type { Metadata } from "next";
import Form from "next/form";
import Link from "next/link";
import { cn } from "cn";
import { Button } from "@/components/ui/button";
import { NATURES } from "@/lib/cas";
import { exigerAdministrateur } from "@/lib/compte";
import { argent, PERIODES } from "@/lib/pilotage";
import { lireDemande, lireRapport, type Rapport } from "@/lib/pilotage-rapport";
import { ecrireDate } from "@/lib/prix";
import { Texte } from "../champs";
import { Filtre } from "../choix";
import { Badge, BOUTON_PAGE, CADRE, EN_TETE_TABLE, Pastille, Vignette, type Teinte } from "../panneau";
import { Actualiser } from "../stock/actualiser";

export const metadata: Metadata = { title: "Rapports" };

const ONGLETS = {
  synthese: "Synthèse",
  produits: "Produits",
  categories: "Catégories",
  vendeurs: "Vendeurs",
  boutiques: "Boutiques",
};
const NOMBRE = new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 0 });
const POURCENT = new Intl.NumberFormat("fr-FR", { style: "percent", maximumFractionDigits: 1 });

type Ecrire = (montant: number) => string;

function Titre({ children, aCote }: { children: React.ReactNode; aCote?: React.ReactNode }) {
  return (
    <div className="flex items-center justify-between gap-3 p-5">
      <h2 className="text-base font-bold">{children}</h2>
      {aCote}
    </div>
  );
}

/** La première colonne est le nom ; les autres sont des chiffres, la dernière en gras. */
function Tableau({ titres, rangees }: { titres: string[]; rangees: { cle: string; cases: React.ReactNode[] }[] }) {
  if (rangees.length === 0) return <p className="px-5 pb-5 text-sm">Rien sur cette période.</p>;
  return (
    <div className="overflow-x-auto">
      <table className="w-full text-sm">
        <thead className={EN_TETE_TABLE}>
          <tr>
            {titres.map((titre) => (
              <th key={titre} className="px-2 py-2.5 font-semibold first:pl-5 last:pr-5">
                {titre}
              </th>
            ))}
          </tr>
        </thead>
        <tbody className="divide-y">
          {rangees.map(({ cle, cases }) => (
            <tr key={cle}>
              {cases.map((contenu, i) => (
                <td
                  key={i}
                  className={cn(
                    "px-2 py-3 first:pl-5 last:pr-5",
                    i > 0 && "whitespace-nowrap",
                    i === cases.length - 1 && "font-bold",
                  )}
                >
                  {contenu}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function Boutiques({ r, ecrire, lien }: { r: Rapport; ecrire: Ecrire; lien?: string }) {
  return (
    <section className={cn(CADRE, "overflow-hidden")}>
      <Titre
        aCote={
          lien && (
            <Link href={lien} className="text-sm font-semibold text-accent-foreground">
              Détail
            </Link>
          )
        }
      >
        Résultats par boutique
      </Titre>
      <Tableau
        titres={["Point de vente", "Ventes", "CA", "Bénéfice net"]}
        rangees={r.boutiques.map((b) => ({
          cle: b.id,
          cases: [b.nom, b.ventes, ecrire(b.ca), ecrire(b.benefice)],
        }))}
      />
    </section>
  );
}

function Rentables({ r, ecrire }: { r: Rapport; ecrire: Ecrire }) {
  const classes = [...r.produits].sort((a, b) => b.benefice - a.benefice).slice(0, 4);
  const sommet = Math.max(1, classes[0]?.benefice ?? 0) * 1.06;
  return (
    <section className={cn(CADRE, "p-5")}>
      <h2 className="flex items-center justify-between gap-3 text-base font-bold">
        Produits les plus rentables
        <ChartColumn aria-hidden className="size-4" />
      </h2>
      {classes.length === 0 ? (
        <p className="mt-3 text-sm">Aucune vente sur cette période.</p>
      ) : (
        <ol className="mt-3 grid gap-3">
          {classes.map((p) => (
            <li key={p.id} className="flex items-center gap-3">
              <Vignette photo={p.photo} />
              <div className="min-w-0 flex-1 text-sm font-bold">
                <p className="flex justify-between gap-3">
                  <Link href={`/catalogue/${p.id}`} className="truncate hover:underline">
                    {p.nom}
                  </Link>
                  <span className="whitespace-nowrap">{ecrire(p.benefice)}</span>
                </p>
                <span className="mt-2 block h-1.5 rounded-full bg-muted">
                  <span
                    className="block h-full rounded-full bg-primary"
                    style={{ width: `${(Math.max(0, p.benefice) / sommet) * 100}%` }}
                  />
                </span>
              </div>
            </li>
          ))}
        </ol>
      )}
    </section>
  );
}

function Valorisation({ r, ecrire }: { r: Rapport; ecrire: Ecrire }) {
  return (
    <section className={cn(CADRE, "p-5")}>
      <h2 className="flex items-center justify-between gap-3 text-base font-bold">
        Valorisation du stock
        <Badge teinte="bleu">{NOMBRE.format(r.stock.pieces)} articles</Badge>
      </h2>
      <dl className="mt-3 divide-y text-sm">
        {[
          ["Au coût d'achat, frais inclus", r.stock.cout],
          ["Au prix de vente", r.stock.vente],
          ["Bénéfice potentiel", r.stock.potentiel],
        ].map(([libelle, montant]) => (
          <div key={libelle} className="flex justify-between gap-3 py-2.5">
            <dt className="text-muted-foreground">{libelle}</dt>
            <dd className="font-bold whitespace-nowrap">{ecrire(Number(montant))}</dd>
          </div>
        ))}
      </dl>
      {r.stock.inconnus > 0 && (
        <p className="text-xs text-muted-foreground">
          {r.stock.inconnus} article(s) sans coût ou sans prix, non comptés en entier.
        </p>
      )}
    </section>
  );
}

function SansVente({ r, jours, tous }: { r: Rapport; jours: number; tous?: boolean }) {
  const montres = tous ? r.invendus : r.invendus.slice(0, 1);
  return (
    <section className={cn(CADRE, "p-5")}>
      <h2 className="flex items-center justify-between gap-3 text-base font-bold">
        Produits sans vente
        <PackageSearch aria-hidden className="size-4" />
      </h2>
      {montres.length === 0 && <p className="mt-3 text-sm">Tout ce qui est en stock s&apos;est vendu.</p>}
      <ul className="mt-3 divide-y">
        {montres.map((i) => (
          <li key={`${i.modele}-${i.point}`} className="divide-y">
            <div className="flex items-center gap-3 px-3 pb-3 pt-1 text-sm">
              <Vignette photo={i.photo} />
              <span className="mr-auto grid min-w-0">
                <span className="truncate font-semibold">{i.nom}</span>
                <span className="text-muted-foreground">
                  {i.stock} unité{i.stock > 1 && "s"} à {i.point_nom.split(" · ").at(-1)}
                </span>
              </span>
              <Badge teinte="orange">
                {jours} jour{jours > 1 && "s"}
              </Badge>
            </div>
            <Link
              href={`/catalogue/${i.modele}`}
              className="flex items-center justify-between gap-3 px-3 py-2.5 text-sm text-muted-foreground hover:bg-muted"
            >
              Vérifier le prix du modèle
              <ChevronRight aria-hidden className="size-4" />
            </Link>
          </li>
        ))}
      </ul>
      {!tous && r.invendus.length > 1 && (
        <Link href="?onglet=produits" className="text-sm text-muted-foreground underline underline-offset-4">
          {r.invendus.length - 1} autre{r.invendus.length > 2 && "s"}
        </Link>
      )}
    </section>
  );
}

function Pertes({ r, ecrire }: { r: Rapport; ecrire: Ecrire }) {
  return (
    <div className="grid gap-4">
      <section className={cn(CADRE, "overflow-hidden")}>
        <Titre>Produits sortis en perte</Titre>
        <Tableau
          titres={["Produit", "Point de vente", "Date", "Nature", "Coût"]}
          rangees={r.sorties.map((s, i) => ({
            cle: String(i),
            cases: [
              <span key="p">
                {s.nom}
                <span className="block text-xs text-muted-foreground">{s.code ?? `Quantité : ${s.quantite}`}</span>
              </span>,
              s.point,
              ecrireDate(s.le),
              NATURES[s.nature],
              s.cout === null ? "inconnu" : ecrire(s.cout),
            ],
          }))}
        />
      </section>
      <section className={cn(CADRE, "overflow-hidden")}>
        <Titre>Ventes à perte</Titre>
        <Tableau
          titres={["Produit", "Point de vente", "Date", "Perdu"]}
          rangees={r.aPerte.map((v, i) => ({
            cle: String(i),
            cases: [v.nom, v.point, ecrireDate(v.le), v.perte === null ? "Taux à saisir" : ecrire(v.perte)],
          }))}
        />
      </section>
    </div>
  );
}

export default async function Rapports({ searchParams }: PageProps<"/analyses">) {
  const { client } = await exigerAdministrateur();
  const adresse = await searchParams;
  const lire = (nom: string) => (typeof adresse[nom] === "string" ? (adresse[nom] as string) : "");
  const demande = lireDemande(lire);
  const r = await lireRapport(client, demande);
  const onglet = lire("onglet") || "synthese";
  const ecrire = (montant: number) => argent(montant, r.devise);
  const jours = (Date.parse(r.fin) - Date.parse(r.debut)) / 86_400_000 + 1;
  const vers = (changements: Record<string, string>) => {
    const suite = new URLSearchParams();
    for (const [nom, valeur] of Object.entries({ ...demande, onglet, ...changements })) {
      if (valeur) suite.set(nom, valeur);
    }
    return `/analyses?${suite}`;
  };
  const fichier = (format: string) => `/analyses/export?${new URLSearchParams({ ...demande, format })}`;

  const chiffres: { libelle: string; montant: number; Icone: React.ElementType; teinte: Teinte; lien?: string }[] = [
    { libelle: "Chiffre d'affaires", montant: r.totaux.ca, Icone: Wallet, teinte: "vert" },
    { libelle: "Pertes constatées", montant: r.pertes, Icone: TriangleAlert, teinte: "orange", lien: vers({ onglet: "pertes" }) },
    { libelle: "Bénéfice net", montant: r.net, Icone: ChartColumn, teinte: "bleu" },
    { libelle: "Valeur du stock", montant: r.stock.cout, Icone: Package, teinte: "ardoise" },
  ];
  const groupes = {
    produits: { titre: "Produit", liste: r.produits },
    categories: { titre: "Catégorie", liste: r.categories },
    vendeurs: { titre: "Vendeur", liste: r.vendeurs },
  }[onglet as "produits" | "categories" | "vendeurs"];

  return (
    <>
      <Actualiser />
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="mr-auto text-2xl font-bold">Rapports</h1>
        <Filtre
          nom="periode"
          libelle="Période"
          valeur={r.periode}
          choix={Object.entries(PERIODES).map(([code, nom]) => ({ code, nom }))}
          Icone={<Calendar aria-hidden className="size-4" />}
        />
        <Button nativeButton={false} variant="outline" render={<a href={fichier("pdf")} />} className={BOUTON_PAGE}>
          <FileText aria-hidden />
          PDF
        </Button>
        <Button nativeButton={false} render={<a href={fichier("excel")} />} className={BOUTON_PAGE}>
          <FileSpreadsheet aria-hidden />
          Excel
        </Button>
      </div>
      {r.periode === "dates" && (
        <Form action="/analyses" className="mt-3 flex flex-wrap items-end gap-3 *:w-full sm:*:w-44">
          <input type="hidden" name="periode" value="dates" />
          <input type="hidden" name="onglet" value={onglet} />
          <Texte nom="debut" libelle="Du" type="date" valeur={r.debut} />
          <Texte nom="fin" libelle="Au" type="date" valeur={r.fin} />
          <Button type="submit" variant="outline" className="h-10 px-4 sm:w-auto! md:h-9">
            Afficher
          </Button>
        </Form>
      )}
      <div className="mt-4 flex flex-wrap items-center justify-between gap-3">
        <nav aria-label="Vue du rapport" className="flex max-w-full flex-wrap gap-1 text-sm font-semibold">
          {Object.entries(ONGLETS).map(([code, nom]) => (
            <Link
              key={code}
              href={vers({ onglet: code })}
              aria-current={onglet === code ? "page" : undefined}
              className={cn(
                "rounded-lg px-3 py-2 text-muted-foreground hover:bg-muted",
                onglet === code && "bg-accent text-accent-foreground",
              )}
            >
              {nom}
            </Link>
          ))}
        </nav>
        <div className="flex flex-wrap gap-2">
          <Filtre
            nom="categorie"
            libelle="Catégorie"
            valeur={demande.categorie}
            choix={[{ code: "", nom: "Toutes les catégories" }, ...r.choix.categories]}
          />
          <Filtre
            nom="vendeur"
            libelle="Vendeur"
            valeur={demande.vendeur}
            choix={[{ code: "", nom: "Tous les vendeurs" }, ...r.choix.vendeurs]}
          />
        </div>
      </div>

      <ul className="mt-4 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        {chiffres.map(({ libelle, montant, Icone, teinte, lien }) => (
          <li key={libelle} className={cn(CADRE, "relative p-4")}>
            <div className="flex items-center gap-2.5">
              <Pastille Icone={Icone} teinte={teinte} />
              <h2 className="text-sm text-muted-foreground">
                {lien ? (
                  <Link href={lien} className="after:absolute after:inset-0">
                    {libelle}
                  </Link>
                ) : (
                  libelle
                )}
              </h2>
            </div>
            <p className="mt-3 text-2xl font-bold break-words">{ecrire(montant)}</p>
          </li>
        ))}
      </ul>
      {(r.totaux.sans_ca > 0 || r.totaux.sans_benefice > 0) && (
        <Link href="/parametres" className="mt-2 block text-sm underline underline-offset-4">
          Chiffres incomplets : un taux ou un coût manque
        </Link>
      )}

      <div className="mt-4">
        {onglet === "synthese" ? (
          <div className="grid items-start gap-4 xl:grid-cols-[minmax(0,4fr)_minmax(0,3fr)]">
            <div className="grid min-w-0 gap-4">
              <Boutiques r={r} ecrire={ecrire} lien={vers({ onglet: "boutiques" })} />
              <Valorisation r={r} ecrire={ecrire} />
            </div>
            <div className="grid min-w-0 gap-4">
              <Rentables r={r} ecrire={ecrire} />
              <SansVente r={r} jours={jours} />
            </div>
          </div>
        ) : onglet === "boutiques" ? (
          <Boutiques r={r} ecrire={ecrire} />
        ) : onglet === "pertes" ? (
          <Pertes r={r} ecrire={ecrire} />
        ) : (
          groupes && (
            <div className="grid gap-4">
              <section className={cn(CADRE, "overflow-hidden")}>
                <Titre>{ONGLETS[onglet as keyof typeof ONGLETS]}</Titre>
                <Tableau
                  titres={[
                    groupes.titre,
                    "Vendus",
                    "CA",
                    ...(onglet === "produits" ? ["Rentabilité"] : ["Ventes"]),
                    "Bénéfice net",
                  ]}
                  rangees={groupes.liste.map((g) => ({
                    cle: g.id,
                    cases: [
                      g.nom,
                      g.quantite,
                      ecrire(g.ca),
                      "rentabilite" in g
                        ? g.rentabilite === null
                          ? "inconnue"
                          : POURCENT.format(g.rentabilite as number)
                        : g.ventes,
                      ecrire(g.benefice),
                    ],
                  }))}
                />
              </section>
              {onglet === "produits" && <SansVente r={r} jours={jours} tous />}
            </div>
          )
        )}
      </div>
    </>
  );
}
