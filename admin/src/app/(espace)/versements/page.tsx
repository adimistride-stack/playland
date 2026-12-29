import { cn } from "cn";
import { Banknote, CalendarDays, CircleCheck, Wallet } from "lucide-react";
import type { Metadata } from "next";
import Form from "next/form";
import Link from "next/link";
import { Button } from "@/components/ui/button";
import { boutiqueChoisie, reference } from "@/lib/boutique";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { lirePeriode, PERIODES } from "@/lib/pilotage";
import { ecrireJourCourt } from "@/lib/prix";
import { cartes, lireComptes, lireVersements, lireVersementsDe, MOYENS, soldeApres, statutDe } from "@/lib/versements";
import { Texte } from "../champs";
import { Filtre } from "../choix";
import { LieuAriane } from "../entete";
import { argentDe, Chiffre, Exporter } from "../inventaires/chiffres";
import { Badge, CADRE, EN_TETE_TABLE } from "../panneau";
import { Actualiser } from "../stock/actualiser";
import { Reponse } from "./formulaire";

export const metadata: Metadata = { title: "Versements" };

export default async function Versements({ searchParams }: PageProps<"/versements">) {
  const { client } = await exigerAdministrateur();
  const demande = await searchParams;
  const lire = (nom: string) => (typeof demande[nom] === "string" ? (demande[nom] as string) : "");
  const { periode, debut, fin } = lirePeriode(lire("periode") || "jour", lire("debut"), lire("fin"));
  const [boutique, tous, attente, devises] = await Promise.all([
    boutiqueChoisie(),
    lireComptes(client, debut, fin),
    lireVersements(client, false),
    lireDevises(client),
  ]);
  const comptes = boutique ? tous.filter(({ point_id }) => point_id === boutique) : tous;
  // Sans choix, le vendeur dont un versement attend ; l'attente est rangée du plus récent au plus ancien.
  const compte =
    comptes.find(({ vendeur }) => vendeur === lire("vendeur")) ??
    comptes.find(({ vendeur }) => attente.some((v) => v.vendeur_id === vendeur)) ??
    comptes.at(0);
  const versements = compte ? await lireVersementsDe(client, [compte.vendeur]) : [];
  const enAttente = versements.filter((v) => !v.confirme_le && !v.refuse_le);
  const choisi = enAttente.find(({ id }) => id === lire("v")) ?? enAttente.at(0);
  const argent = argentDe(devises);
  const adresse = (autres: Record<string, string>) => {
    const suite = new URLSearchParams({ periode, ...(periode === "dates" && { debut, fin }), ...autres });
    return `/versements?${suite}`;
  };
  const totaux = compte && cartes(compte);
  const solde = compte && choisi ? soldeApres(compte, choisi) : null;

  return (
    <div>
      <Actualiser />
      {compte && boutique && <LieuAriane nom={compte.point} />}
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="mr-auto text-2xl font-bold">Suivi des versements</h1>
        <Filtre
          nom="periode"
          libelle="Période"
          valeur={periode}
          Icone={<CalendarDays aria-hidden className="size-4 shrink-0" />}
          choix={Object.entries(PERIODES).map(([code, nom]) => ({ code, nom }))}
        />
        <Exporter href={`/versements/export?${new URLSearchParams({ periode, debut, fin })}`} />
      </div>
      {(periode === "dates" || lire("periode") === "dates") && (
        <Form action="/versements" className="mt-3 flex flex-wrap items-end justify-end gap-3">
          <input type="hidden" name="periode" value="dates" />
          <Texte nom="debut" libelle="Du" type="date" valeur={debut} />
          <Texte nom="fin" libelle="Au" type="date" valeur={fin} />
          <Button type="submit" variant="outline" className="h-10 px-4 md:h-9">
            Afficher
          </Button>
        </Form>
      )}

      {!compte || !totaux ? (
        <p className="mt-4 text-muted-foreground">Aucun vendeur dans ce point de vente.</p>
      ) : (
        <>
          <div className="mt-4 grid gap-4 md:grid-cols-3">
            <Chiffre
              libelle="Encaissements"
              valeur={argent(totaux.encaissements, compte.devise)}
              Icone={Banknote}
              teinte="bleu"
            >
              {compte.rembourse > 0 && (
                <p className="text-xs text-muted-foreground">
                  Remboursé aux clients : {argent(compte.rembourse, compte.devise)}
                </p>
              )}
            </Chiffre>
            <Chiffre
              libelle="Versements confirmés"
              valeur={argent(totaux.confirmes, compte.devise)}
              Icone={CircleCheck}
              teinte="vert"
            />
            <Chiffre libelle="Solde dû" valeur={argent(totaux.du, compte.devise)} Icone={Wallet} teinte="orange" />
          </div>

          <section className={cn(CADRE, "mt-4 overflow-hidden")}>
            <div className="flex flex-wrap items-center justify-between gap-2 p-4">
              <h2 className="font-bold break-words">Versements de {compte.nom}</h2>
              <Link
                href={`/historique?${new URLSearchParams({ genre: "versement", q: compte.nom })}`}
                className="text-sm font-semibold text-accent-foreground"
              >
                Historique
              </Link>
            </div>
            {versements.length === 0 ? (
              <p className="border-t p-4 text-sm">Aucun versement.</p>
            ) : (
              <table className="w-full text-sm">
                <thead className={cn(EN_TETE_TABLE, "border-y max-md:sr-only")}>
                  <tr>
                    {["Référence", "Date", "Moyen", "Montant", "Statut"].map((titre) => (
                      <th key={titre} className="px-4 py-2 font-semibold">
                        {titre}
                      </th>
                    ))}
                  </tr>
                </thead>
                <tbody className="divide-y">
                  {versements.map((v) => {
                    const [statut, teinte] = statutDe(v);
                    const nom = reference("VR", v.numero);
                    return (
                      <tr key={v.id} className="max-md:grid max-md:grid-cols-2 max-md:py-2">
                        <td className="px-4 py-3 max-md:py-1">
                          {teinte === "orange" ? (
                            <Link href={adresse({ vendeur: compte.vendeur, v: v.id })} scroll={false} className="underline underline-offset-4">
                              {nom}
                            </Link>
                          ) : (
                            nom
                          )}
                        </td>
                        <td className="px-4 py-3 max-md:py-1 max-md:text-right">{ecrireJourCourt(v.date_versement)}</td>
                        <td className="px-4 py-3 max-md:py-1">{MOYENS[v.moyen]}</td>
                        <td className="px-4 py-3 font-semibold max-md:py-1 max-md:text-right">
                          {argent(v.montant, v.devise)}
                          {v.confirme_le && v.devise !== v.devise_due && (
                            <span className="block text-xs font-normal text-muted-foreground">
                              Compté {argent(v.montant_du!, v.devise_due)} au taux du jour du versement
                            </span>
                          )}
                        </td>
                        <td className="px-4 py-3 max-md:col-span-2 max-md:py-1">
                          <Badge teinte={teinte}>{statut}</Badge>
                          {v.motif_refus && <span className="block text-xs break-words text-muted-foreground">{v.motif_refus}</span>}
                          {v.recu && teinte !== "orange" && (
                            <a href={`/photos/recus/${v.id}`} target="_blank" className="block text-xs underline">
                              Reçu joint
                            </a>
                          )}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            )}
          </section>

          {choisi && (
            <section className={cn(CADRE, "mt-4 grid gap-4 p-4")}>
              <div className="flex flex-wrap items-center justify-between gap-2">
                <h2 className="font-bold">Confirmer le versement {reference("VR", choisi.numero)}</h2>
                <Badge teinte="bleu">{MOYENS[choisi.moyen]}</Badge>
              </div>
              <p className="flex flex-wrap justify-between gap-2 text-sm">
                <span className="text-muted-foreground">Solde après confirmation</span>
                <span className="font-semibold">
                  {solde === null ? "Converti au taux du jour du versement" : argent(solde, compte.devise)}
                </span>
              </p>
              <Reponse key={choisi.id} versement={choisi.id} recu={choisi.recu} />
            </section>
          )}

          {comptes.length > 1 && (
            <details className="mt-4">
              <summary className="cursor-pointer text-sm font-semibold text-accent-foreground">Solde par vendeur</summary>
              <ul className={cn(CADRE, "mt-2 divide-y px-4 text-sm")}>
                {comptes.map((autre) => (
                  <li key={autre.vendeur} className="flex flex-wrap justify-between gap-2 py-2">
                    <Link href={adresse({ vendeur: autre.vendeur })} className="underline-offset-4 hover:underline">
                      <span className="font-semibold">{autre.nom}</span> · {autre.point}
                    </Link>
                    <span>
                      {argent(cartes(autre).du, autre.devise)}
                      {attente.some((v) => v.vendeur_id === autre.vendeur) && " · en attente"}
                    </span>
                  </li>
                ))}
              </ul>
            </details>
          )}
        </>
      )}
    </div>
  );
}
