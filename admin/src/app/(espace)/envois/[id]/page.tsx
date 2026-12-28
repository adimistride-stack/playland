import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { lireModeles } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import {
  ecrireJour,
  FRAIS,
  lireCouts,
  lireEnvoi,
  lireUnites,
  nomDuModele,
  STATUTS,
  type Cout,
  type Envoi,
  type Saisie,
} from "@/lib/envois";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { ecrireDate, ecrireMontant, lireDeviseReference } from "@/lib/prix";
import { Impression } from "../../etiquettes/impression";
import { Panneau } from "../../panneau";
import { FormulaireCouts, FormulaireEnvoi } from "../formulaire";
import { Depart, Scans } from "./depart";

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

export default async function FicheEnvoi({ params }: PageProps<"/envois/[id]">) {
  const { client } = await exigerAdministrateur();
  const { id } = await params;
  const envoi = await lireEnvoi(client, id);
  if (!envoi) notFound();
  const [couts, unites, devises, reference, points, modeles] = await Promise.all([
    lireCouts(client, id),
    lireUnites(client, id),
    lireDevises(client),
    lireDeviseReference(client),
    lirePointsDeVente(client),
    lireModeles(client),
  ]);
  const enPreparation = envoi.statut === "preparation";
  const telephones = envoi.lignes
    .filter(({ modele }) => modele.suivi === "unite")
    .map(({ modele, quantite }) => ({ id: modele.id, nom: nomDuModele(modele), quantite }));
  const formulaire = {
    id,
    saisie: saisieDe(envoi, reference),
    modeles: modeles.map((modele) => ({ code: modele.id, nom: nomDuModele(modele) })),
    devises: devises.map(({ code, libelle }) => ({ code, nom: `${libelle} (${code})` })),
  };
  return (
    <>
      <div className="flex flex-wrap items-baseline justify-between gap-x-6 gap-y-1">
        <h1 className="text-2xl font-bold break-words">{envoi.reference}</h1>
        <p className="font-semibold">{STATUTS[envoi.statut]}</p>
      </div>
      <p className="mt-1 text-muted-foreground">
        {envoi.point.nom}, {envoi.point.ville}.{" "}
        {envoi.parti_le ? `Parti le ${ecrireDate(envoi.parti_le)}` : `Départ prévu le ${ecrireJour(envoi.date_envoi)}`}
      </p>
      <div className="mt-4 grid gap-4">
        {enPreparation && (
          <FormulaireEnvoi
            {...formulaire}
            points={points.map(({ id: code, nom, ville }) => ({ code, nom: `${nom}, ${ville}` }))}
          />
        )}
        <CoutDeRevient
          envoi={envoi}
          couts={couts}
          ecrire={(montant) => ecrireMontant(montant, reference, devises)}
          reference={reference}
        />
        <Panneau titre="Étiquettes">
          <Impression cachees={{ envoi: id }}>
            {envoi.lignes.some(({ modele }) => modele.suivi === "quantite") && (
              <label className="col-span-full flex min-h-12 cursor-pointer items-center gap-3">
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
        </Panneau>
        {telephones.length > 0 && (
          <Scans envoi={id} telephones={telephones} unites={unites} modifiable={enPreparation} />
        )}
        {enPreparation ? (
          <Depart
            envoi={id}
            reference={envoi.reference}
            attendus={telephones.reduce((total, { quantite }) => total + quantite, 0)}
            scannes={unites.length}
          />
        ) : (
          <FormulaireCouts {...formulaire} />
        )}
      </div>
    </>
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
        <dl className="mb-4 grid grid-cols-[repeat(auto-fit,minmax(min(100%,12rem),1fr))] gap-4">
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
