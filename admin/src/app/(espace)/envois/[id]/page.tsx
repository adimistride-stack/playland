import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { lireModeles } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import {
  compterEtiquettes,
  FRAIS,
  lireAlertes,
  lireCouts,
  lireEnvoi,
  lireSignalements,
  lireTransferes,
  lireUnites,
  nomDuModele,
  STATUTS,
  type Alerte,
  type Cout,
  type Envoi,
  type Saisie,
  type Unite,
} from "@/lib/envois";
import { ecrireDate, ecrireMontant, lireDeviseReference } from "@/lib/prix";
import { Impression } from "../../etiquettes/impression";
import { Colonne, Panneau, Rangee } from "../../panneau";
import { lirePreparation } from "../donnees";
import { FormulaireCouts } from "../formulaire";
import { Preparation } from "../preparation";
import { Scans } from "./depart";
import { Manquants, Rouvrir, Signalements } from "./ecarts";

export const metadata: Metadata = { title: "Envoi" };

const ecrireNombre = (nombre: number) => String(nombre).replace(".", ",");

function saisieDe(envoi: Envoi, reference: string): Saisie {
  return {
    reference: envoi.reference,
    point: envoi.point_de_vente,
    date: envoi.date_envoi,
    lignes: envoi.lignes.map(({ modele, quantite, cout }) => ({
      modele: modele.id,
      quantite: String(quantite),
      prix: cout ? ecrireNombre(cout.prix_achat) : "",
      devise: cout?.devise ?? reference,
    })),
    frais: FRAIS.map(({ nature }) => {
      const frais = envoi.frais.find((connu) => connu.nature === nature);
      return { nature, montant: frais ? ecrireNombre(frais.montant) : "", devise: frais?.devise ?? reference };
    }),
  };
}

export default async function FicheEnvoi({ params, searchParams }: PageProps<"/envois/[id]">) {
  const { client } = await exigerAdministrateur();
  const { id } = await params;
  const envoi = await lireEnvoi(client, id);
  if (!envoi) notFound();
  const enPreparation = envoi.statut === "preparation";
  const [couts, unites, alertes, signalements, devises, reference, modeles] = await Promise.all([
    lireCouts(client, id),
    lireUnites(client, id),
    lireAlertes(client, id),
    lireSignalements(client, id),
    lireDevises(client),
    lireDeviseReference(client),
    lireModeles(client),
  ]);
  const telephones = envoi.lignes
    .filter(({ modele }) => modele.suivi === "unite")
    .map(({ modele, quantite }) => ({ id: modele.id, nom: nomDuModele(modele), quantite }));
  const formulaire = {
    id,
    saisie: saisieDe(envoi, reference),
    modeles: modeles.map((modele) => ({ code: modele.id, nom: nomDuModele(modele) })),
    devises: devises.map(({ code, libelle }) => ({ code, nom: `${libelle} (${code})` })),
  };
  const scans = telephones.length > 0 && (
    <Scans
      envoi={id}
      telephones={telephones}
      unites={unites.filter(({ au_depart }) => au_depart)}
      modifiable={enPreparation}
    />
  );
  const etiquettes = (
    <Impression cachees={{ envoi: id }}>
      {envoi.lignes.some(({ modele }) => modele.suivi === "quantite") && (
        <label className="col-span-full flex min-h-9 cursor-pointer items-center gap-3">
          <input
            type="checkbox"
            name="accessoires"
            value="1"
            // Sans téléphone, il n'y a que les accessoires à imprimer.
            defaultChecked={telephones.length === 0}
            className="size-5 shrink-0 accent-foreground"
          />
          Ajouter une étiquette par accessoire
        </label>
      )}
    </Impression>
  );
  if (enPreparation) {
    const [preparation, attribues] = await Promise.all([lirePreparation(client), compterEtiquettes(client, id)]);
    const complet = couts.every(({ cout_unitaire }) => cout_unitaire !== null);
    return (
      <Preparation
        id={id}
        saisie={formulaire.saisie}
        points={preparation.points}
        modeles={preparation.modeles}
        devises={preparation.devises}
        taux={preparation.taux}
        etiquetage={envoi.etiquetage}
        attribues={attribues}
        avertissement={(await searchParams).reprendre ? "L'envoi est enregistré, mais n'est pas parti. Validez à nouveau pour voir pourquoi." : undefined}
        scans={scans || undefined}
        impression={
          <details className="text-sm">
            <summary className="cursor-pointer text-muted-foreground">Autre papier</summary>
            <div className="@container pt-3">{etiquettes}</div>
          </details>
        }
        details={
          complet && (
            <details className="col-span-full text-sm">
              <summary className="cursor-pointer text-muted-foreground">Coût par modèle, en {reference}</summary>
              <ul>
                {envoi.lignes.map(({ modele }) => {
                  const cout = couts.find((c) => c.modele === modele.id);
                  return (
                    <li key={modele.id} className="flex justify-between gap-3 py-1.5">
                      <span>{modele.nom}</span>
                      <span className="font-semibold">
                        {cout?.cout_unitaire != null && ecrireMontant(cout.cout_unitaire, reference, devises)}
                      </span>
                    </li>
                  );
                })}
              </ul>
            </details>
          )
        }
      />
    );
  }
  const transferes = await lireTransferes(client, id);
  return (
    <>
      <div className="flex flex-wrap items-baseline gap-x-4 gap-y-1">
        <h1 className="text-2xl font-bold break-words">{envoi.reference}</h1>
        <p className="font-semibold">{STATUTS[envoi.statut]}</p>
      </div>
      <p className="mt-1 text-muted-foreground">
        {envoi.origine ? `Transfert de ${envoi.origine.nom} vers ${envoi.point.nom}` : envoi.point.nom}.{" "}
        {envoi.parti_le && `Parti le ${ecrireDate(envoi.parti_le)}`}
      </p>
      {signalements.length > 0 && (
        <div className="mt-4">
          <Signalements
            envoi={id}
            signalements={signalements.map(({ cree_le, ...signale }) => ({ ...signale, date: ecrireDate(cree_le) }))}
            modeles={modeles.map((modele) => ({
              code: modele.id,
              nom: nomDuModele(modele),
              codes: modele.codes.map((code) => code.toUpperCase()),
              present: envoi.lignes.some((ligne) => ligne.modele.id === modele.id),
            }))}
            devises={formulaire.devises}
            reference={reference}
          />
        </div>
      )}
      <Rangee>
        <Colonne>
          <Reception envoi={envoi} unites={unites} alertes={alertes} transferes={transferes} />
          {scans}
        </Colonne>
        <CoutDeRevient
          envoi={envoi}
          couts={couts}
          ecrire={(montant) => ecrireMontant(montant, reference, devises)}
          reference={reference}
        />
        <Panneau titre="Étiquettes">{etiquettes}</Panneau>
      </Rangee>
      <div className="mt-4">
        <FormulaireCouts {...formulaire} />
      </div>
    </>
  );
}

function Reception({
  envoi,
  unites,
  alertes,
  transferes,
}: {
  envoi: Envoi;
  unites: Unite[];
  alertes: Alerte[];
  /** Repartis depuis vers une autre boutique, donc reçus ici. */
  transferes: Map<string, number>;
}) {
  const cloture = envoi.statut === "recu";
  const lignes = envoi.lignes.map(({ modele, quantite, recue }) => ({
    id: modele.id,
    nom: nomDuModele(modele),
    quantite,
    recu:
      modele.suivi === "quantite"
        ? recue
        : unites.filter((unite) => unite.modele === modele.id && unite.recue_le).length + (transferes.get(modele.id) ?? 0),
  }));
  const somme = (champ: "recu" | "quantite") => lignes.reduce((total, ligne) => total + ligne[champ], 0);
  return (
    <Panneau titre="Réception">
      <p className="mb-3 text-2xl font-bold">
        {somme("recu")} reçus sur {somme("quantite")}
        {cloture && lignes.every(({ recu, quantite }) => recu === quantite) && ", aucun écart"}
      </p>
      <ul className="divide-y border-t">
        {lignes.map(({ id, nom, quantite, recu }) => (
          <li key={id} className="flex flex-wrap justify-between gap-x-3 py-2">
            <span className="min-w-0 font-semibold break-words">{nom}</span>
            <span>
              {recu} sur {quantite}
              {recu > quantite && `, ${recu - quantite} en surplus`}
              {cloture && recu < quantite && `, il en manque ${quantite - recu}`}
            </span>
          </li>
        ))}
      </ul>
      {cloture && (
        <Manquants
          envoi={envoi.id}
          telephones={unites
            .filter(({ recue_le }) => !recue_le)
            .map(({ code, modele, statut }) => ({
              code,
              nom: lignes.find(({ id }) => id === modele)?.nom ?? "",
              perdu: statut === "perdu",
            }))}
        />
      )}
      {alertes.length > 0 && (
        <>
          <h3 className="mt-6 font-semibold">À vérifier</h3>
          <ul className="mt-2 max-h-80 divide-y overflow-y-auto border-t">
            {alertes.map(({ id, faite_le, refus, auteur }) => (
              <li key={id} className="grid py-3">
                <span className="break-words">{refus ?? "L'heure du téléphone était fausse."}</span>
                <span className="text-sm text-muted-foreground">
                  {auteur.nom}, {ecrireDate(faite_le)}
                </span>
              </li>
            ))}
          </ul>
        </>
      )}
      {cloture && <Rouvrir envoi={envoi.id} reference={envoi.reference} />}
    </Panneau>
  );
}

function CoutDeRevient({
  envoi,
  couts,
  ecrire,
  reference,
}: {
  envoi: Envoi;
  couts: Cout[];
  ecrire: (montant: number) => string;
  reference: string;
}) {
  const complet = couts.every(({ cout_unitaire }) => cout_unitaire !== null);
  const somme = (champ: "valeur" | "frais") => couts.reduce((total, cout) => total + (cout[champ] ?? 0), 0);
  return (
    <Panneau titre="Coût de revient">
      <p className="mb-3 text-sm text-muted-foreground">
        En {reference}, {envoi.parti_le ? "aux taux conservés au départ" : "aux taux du jour ; ils seront conservés au départ"}.
      </p>
      {complet ? (
        <dl className="mb-4 grid grid-cols-[repeat(auto-fill,minmax(min(100%,12rem),1fr))] gap-4">
          {[
            ["Achat", somme("valeur")] as const,
            ["Frais d'approche", somme("frais")] as const,
            ["Total", somme("valeur") + somme("frais")] as const,
          ].map(([nom, montant]) => (
            <div key={nom}>
              <dt className="text-sm text-muted-foreground">{nom}</dt>
              <dd className="text-2xl font-bold">{ecrire(montant)}</dd>
            </div>
          ))}
        </dl>
      ) : (
        <p className="mb-4">
          <Link href="/devises" className="font-semibold underline underline-offset-4">
            Taux à saisir
          </Link>{" "}
          pour calculer les coûts{envoi.parti_le && ", puis enregistrez à nouveau les coûts de cet envoi"}.
        </p>
      )}
      <ul className="divide-y border-t">
        {envoi.lignes.map(({ modele, quantite }) => {
          const cout = couts.find((calcule) => calcule.modele === modele.id);
          return (
            <li key={modele.id} className="grid grid-cols-2 gap-x-6 py-3 last:pb-0 @2xl:grid-cols-4">
              <span className="col-span-full font-semibold break-words @2xl:col-span-1">{nomDuModele(modele)}</span>
              <span>{quantite} pièces</span>
              <span className="text-right @2xl:text-left">
                {cout?.frais != null && `${ecrire(cout.frais)} de frais`}
              </span>
              <span className="col-span-full font-semibold @2xl:col-span-1 @2xl:text-right">
                {cout?.cout_unitaire != null ? `${ecrire(cout.cout_unitaire)} l'unité` : "Taux à saisir"}
              </span>
            </li>
          );
        })}
      </ul>
    </Panneau>
  );
}
