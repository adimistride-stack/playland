import type { Metadata } from "next";
import { CorpsPagine } from "../pagination";
import { ArrowRightLeft, PackageOpen, QrCode } from "lucide-react";
import Link from "next/link";
import { buttonVariants } from "@/components/ui/button";
import { boutiqueChoisie } from "@/lib/boutique";
import { lireModeles } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { tracer } from "@/lib/planche-pdf";
import { ecrireMoment } from "@/lib/prix";
import {
  chercherTelephone,
  consulterStock,
  ETATS,
  filtrerStock,
  histoire,
  lignesStock,
  lireFiches,
  STATUTS_TELEPHONE,
  type Etat,
  type Telephone,
} from "@/lib/stock";
import { cn } from "cn";
import { BarreListe, CHOIX } from "../catalogue/barre-liste";
import { Vignette } from "../catalogue/vignette";
import { Actualiser } from "./actualiser";
import { FicheTelephone } from "./fiche";
import { Actions, Etiquette, Imeis, Panneau } from "./suivi";

export const metadata: Metadata = { title: "Stock" };

const PASTILLE = "inline-block rounded-full px-2.5 py-1 text-xs font-semibold whitespace-nowrap";
const VERT = "bg-accent text-accent-foreground";
const BLEU = "bg-[#eaf3ff] text-[#286bce] dark:bg-[#15304f] dark:text-[#9cc3f5]";
const ORANGE = "bg-[#ffefdf] text-[#bc590b] dark:bg-[#43290f] dark:text-[#f3b680]";
const TONS: Record<Etat, string> = { disponible: VERT, faible: ORANGE, epuise: "bg-muted text-muted-foreground" };
const STATUTS = [...Object.entries(ETATS), ["transit", "En transit"]];
const simple = (texte: string) => texte.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();

export default async function Stock({ searchParams }: PageProps<"/stock">) {
  const { client } = await exigerAdministrateur();
  const demande = await searchParams;
  const lire = (nom: string) => (typeof demande[nom] === "string" ? (demande[nom] as string).trim() : "");
  const [q, statut, modele, code] = [lire("q"), lire("statut"), lire("modele"), lire("code")];
  const point = await boutiqueChoisie();
  const [stock, trouves, modeles] = await Promise.all([
    consulterStock(client),
    q ? chercherTelephone(client, q) : [],
    lireModeles(client),
  ]);
  // Dans l'ordre du catalogue, comme sur les planches 03 et 04.
  const rang = new Map(modeles.map((m, i) => [m.id, i]));

  const mots = simple(q).split(/\s+/).filter(Boolean);
  const lignes = lignesStock(filtrerStock(stock, { point: point ?? undefined })).filter(
    (ligne) =>
      (!statut || (statut === "transit" ? ligne.transit > 0 : ligne.etat === statut)) &&
      (mots.every((mot) => simple(`${ligne.nom} ${ligne.description} ${ligne.categorie_nom}`).includes(mot)) ||
        trouves.some((t) => t.modele_id === ligne.modele)),
  );
  lignes.sort((a, b) => (rang.get(a.modele) ?? 0) - (rang.get(b.modele) ?? 0));
  const choisie =
    lignes.find((l) => l.modele === modele) ??
    lignes.find((l) => l.modele === trouves.at(0)?.modele_id) ??
    lignes.at(0);
  // Le téléphone montré : celui demandé, celui trouvé, sinon le premier en stock du modèle choisi.
  const vise =
    code ||
    (!modele && trouves.at(0)?.code) ||
    choisie?.points.flatMap((p) => p.telephones.map((t) => t.code)).at(0) ||
    "";
  const telephone = vise ? (await chercherTelephone(client, vise)).find((t) => t.code === vise) : undefined;

  const adresse = (ajout: Record<string, string>) => {
    const garde = Object.entries({ q, statut, ...ajout }).filter(([, v]) => v);
    return `/stock?${new URLSearchParams(garde)}`;
  };

  return (
    <>
      <Actualiser />
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-[1.625rem] leading-tight font-bold">Stock</h1>
        <div className="flex flex-wrap gap-2">
          <Link href="/stock/ajouter" className={cn(buttonVariants({ variant: "outline" }), "h-9 px-3")}>
            <PackageOpen aria-hidden />
            Stock de départ
          </Link>
          <Link href="/etiquettes" className={cn(buttonVariants({ variant: "outline" }), "h-9 px-3")}>
            <QrCode aria-hidden />
            Étiquettes
          </Link>
          <Link href="/stock/transfert" className={cn(buttonVariants(), "h-9 px-3")}>
            <ArrowRightLeft aria-hidden />
            Nouveau transfert
          </Link>
        </div>
      </div>
      <div className="mt-4 grid items-start gap-4 xl:grid-cols-[minmax(0,1fr)_minmax(19rem,27rem)]">
        <section className="min-w-0 overflow-clip rounded-xl border bg-card shadow-xs">
          <BarreListe action="/stock" recherche={q} invite="Modèle, code interne ou IMEI">
            <select key={statut} name="statut" defaultValue={statut} aria-label="Statut" className={CHOIX}>
              <option value="">Tous les statuts</option>
              {STATUTS.map(([valeur, nom]) => (
                <option key={valeur} value={valeur}>
                  {nom}
                </option>
              ))}
            </select>
          </BarreListe>
          {lignes.length === 0 ? (
            <p className="border-t p-4 text-muted-foreground">
              {stock.length === 0 ? "Aucune marchandise reçue pour l'instant." : "Aucun produit pour ce choix."}
            </p>
          ) : (
            <table className="w-full table-fixed text-left text-sm">
              <thead className="border-y bg-muted text-xs text-muted-foreground">
                <tr>
                  <th scope="col" className="px-3 py-2.5 font-semibold sm:px-4">
                    Produit
                  </th>
                  <th scope="col" className="w-14 px-1 py-2.5 font-semibold sm:w-[13%]">
                    En stock
                  </th>
                  <th scope="col" className="w-14 px-1 py-2.5 font-semibold sm:w-[13%]">
                    En transit
                  </th>
                  <th scope="col" className="hidden w-[9%] px-1 py-2.5 font-semibold sm:table-cell">
                    Seuil
                  </th>
                  <th scope="col" className="w-28 px-1 py-2.5 font-semibold sm:w-[19%]">
                    État
                  </th>
                </tr>
              </thead>
              <CorpsPagine className="divide-y">
                {lignes.map((ligne) => (
                  <tr key={ligne.modele} className="relative hover:bg-muted/60">
                    <td className="px-3 py-2 sm:px-4">
                      <Link
                        href={adresse({ modele: ligne.modele })}
                        scroll={false}
                        aria-current={ligne.modele === choisie?.modele ? "true" : undefined}
                        className="flex items-center gap-2.5 outline-none after:absolute after:inset-0 focus-visible:after:ring-3 focus-visible:after:ring-ring/50"
                      >
                        <Vignette photo={ligne.photo} className="max-sm:hidden" />
                        <span className="min-w-0">
                          <span className="block font-semibold break-words">{ligne.nom}</span>
                          <span className="block text-xs break-words text-muted-foreground">{ligne.description}</span>
                        </span>
                      </Link>
                    </td>
                    <td className="px-1 font-bold">{ligne.disponible}</td>
                    <td className="px-1">{ligne.transit}</td>
                    <td className="hidden px-1 sm:table-cell">{ligne.seuil ?? "-"}</td>
                    <td className="px-1">
                      <span className={cn(PASTILLE, TONS[ligne.etat])}>{ETATS[ligne.etat]}</span>
                    </td>
                  </tr>
                ))}
              </CorpsPagine>
            </table>
          )}
        </section>
        {telephone ? (
          <Unite
            key={telephone.code}
            telephone={telephone}
            client={client}
            autres={(choisie?.points ?? []).flatMap((p) =>
              p.telephones.filter((t) => t.code !== telephone.code).map((t) => ({ code: t.code, point: p.nom })),
            )}
            adresse={(autre) => adresse({ modele: telephone.modele_id, code: autre })}
          />
        ) : (
          choisie && (
            <Panneau titre={choisie.par_unite ? "Suivi à l'unité" : "Suivi par quantité"}>
              <div className="flex items-center gap-3">
                <Vignette photo={choisie.photo} className="size-16" />
                <div className="min-w-0">
                  <p className="font-semibold break-words">{choisie.nom}</p>
                  <p className="text-sm break-words text-muted-foreground">{choisie.description}</p>
                </div>
              </div>
              <ul className="divide-y text-sm">
                {choisie.points.map((p) => (
                  <li key={p.point} className="flex justify-between gap-3 py-2.5">
                    <span className="min-w-0 break-words text-muted-foreground">{p.nom}</span>
                    <span className="font-semibold">
                      {p.disponible} en stock{p.transit > 0 && `, ${p.transit} en transit`}
                    </span>
                  </li>
                ))}
              </ul>
              {!choisie.par_unite && <Accessoire client={client} modele={choisie.modele} />}
              <Actions transfert={choisie.disponible > 0 ? `/stock/transfert?modele=${choisie.modele}` : undefined} />
            </Panneau>
          )
        )}
      </div>
    </>
  );
}

/** Les étiquettes de la boîte d'un accessoire s'impriment d'ici. */
async function Accessoire({ client, modele }: { client: Parameters<typeof lireModeles>[0]; modele: string }) {
  const codes = (await lireModeles(client)).find((m) => m.id === modele)?.codes ?? [];
  return (
    <p className="flex flex-wrap items-center justify-between gap-2 text-sm">
      <span className="text-muted-foreground">{codes.join(", ")}</span>
      <a
        href={`/etiquettes/pdf?${new URLSearchParams({ modele, nombre: "24", format: "a4-24", type: "barres" })}`}
        target="_blank"
        className="font-semibold text-accent-foreground underline-offset-4 hover:underline"
      >
        Imprimer en PDF
      </a>
    </p>
  );
}

async function Unite({
  telephone,
  client,
  autres,
  adresse,
}: {
  telephone: Telephone;
  client: Parameters<typeof lireFiches>[0];
  autres: { code: string; point: string }[];
  adresse: (code: string) => string;
}) {
  const fiche = (await lireFiches(client, [telephone.code])).at(0);
  const { code, statut } = telephone;
  return (
    <Panneau
      titre="Suivi à l'unité"
      menu={
        <>
          <Link href={`/catalogue?modele=${telephone.modele_id}`} className="font-semibold underline underline-offset-4">
            Voir la fiche du modèle
          </Link>
          <FicheTelephone code={code} fiche={fiche} />
          {autres.length > 0 && (
            <div className="border-t pt-2">
              <p className="font-semibold">Autres téléphones en stock</p>
              <ul className="mt-1 max-h-48 overflow-y-auto">
                {autres.map((autre) => (
                  <li key={autre.code}>
                    <Link href={adresse(autre.code)} scroll={false} className="underline underline-offset-4">
                      {autre.code}
                    </Link>
                    <span className="text-muted-foreground"> · {autre.point}</span>
                  </li>
                ))}
              </ul>
            </div>
          )}
        </>
      }
    >
      <div className="flex items-center gap-3">
        <Vignette photo={telephone.photo} className="size-16" />
        <div className="min-w-0 flex-1">
          <p className="font-semibold break-words">{telephone.modele}</p>
          <p className="text-sm break-words text-muted-foreground">
            {[code, telephone.description.split(" · ")[0]].filter(Boolean).join(" · ")}
          </p>
        </div>
        <span className={cn(PASTILLE, statut === "en_stock" ? VERT : statut === "en_transit" ? BLEU : ORANGE)}>
          {STATUTS_TELEPHONE[statut]}
        </span>
      </div>
      <Imeis code={code} imeis={telephone.imeis} />
      <Etiquette code={code} barres={tracer(code, "barres")} qr={tracer(code, "qr")} />
      <div className="text-sm">
        <h3 className="font-bold">Historique du téléphone</h3>
        <ul>
          {histoire(telephone).map(({ le, texte }, rang) => (
            <li key={rang} className="flex justify-between gap-3 border-b py-3 last:border-b-0">
              <span className="text-muted-foreground">{ecrireMoment(le)}</span>
              <span className="text-right font-semibold">{texte}</span>
            </li>
          ))}
        </ul>
      </div>
      <Actions code={code} transfert={statut === "en_stock" ? `/stock/transfert?code=${code}` : undefined} />
    </Panneau>
  );
}
