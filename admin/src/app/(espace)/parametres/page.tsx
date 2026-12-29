import type { Metadata } from "next";
import { cn } from "cn";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { DESTINATAIRES, lireReglage, nommerDevise } from "@/lib/parametres";
import { aujourdhui } from "@/lib/pilotage";
import { ecrireDate, ecrireTaux, lireHistoriqueTaux, lireTaux } from "@/lib/prix";
import { CADRE } from "../panneau";
import { Formulaire } from "./formulaire";

export const metadata: Metadata = { title: "Paramètres" };

export default async function Parametres({ searchParams }: PageProps<"/parametres">) {
  const { client } = await exigerAdministrateur();
  const historique = (await searchParams).historique === "1";
  const [devises, taux, passes, reglage] = await Promise.all([
    lireDevises(client),
    lireTaux(client),
    historique ? lireHistoriqueTaux(client) : [],
    lireReglage(client),
  ]);
  const nom = (code: string) => nommerDevise(code, devises.find((d) => d.code === code)?.libelle ?? code);
  return (
    <>
      <Formulaire
        devises={devises.map(({ code }) => ({ code, nom: nom(code) }))}
        reference={reglage.devise_reference}
        taux={Object.fromEntries(
          taux.map((t) => [t.devise, `${ecrireTaux(t.taux)} ${t.devise === "XAF" || t.devise === "XOF" ? "FCFA" : t.devise}`]),
        )}
        locale="XAF"
        aujourdhui={aujourdhui()}
        delai={reglage.delai_annulation}
        destinataire={reglage.destinataire_mobile}
        destinataires={Object.entries(DESTINATAIRES).map(([code, texte]) => ({ code, nom: texte }))}
      >
        <section className={cn(CADRE, "p-5")}>
          <h2 className="mb-3 text-base font-bold">Notifications</h2>
          <p className="text-sm text-muted-foreground">
            L&apos;envoi de notifications n&apos;est pas encore en place. Ce qui attend une décision est listé sous la
            cloche.
          </p>
        </section>
        <section className={cn(CADRE, "p-5")}>
          <h2 className="mb-3 text-base font-bold">Sauvegardes</h2>
          <p className="text-sm text-muted-foreground">Aucune copie automatique n&apos;est en place.</p>
        </section>
      </Formulaire>
      {historique && (
        <section className={cn(CADRE, "mt-4 p-5")}>
          <h2 className="mb-2 text-base font-bold">Historique des taux</h2>
          <ul className="divide-y text-sm">
            {passes.map(({ id, devise, taux: valeur, debut, auteur }) => (
              <li key={id} className="flex flex-wrap justify-between gap-x-4 py-2">
                <span className="font-semibold">
                  1 EUR = {ecrireTaux(valeur)} {devise}
                </span>
                <span className="text-muted-foreground">
                  {ecrireDate(debut)}, {auteur?.nom ?? "parité fixe à l'installation"}
                </span>
              </li>
            ))}
          </ul>
        </section>
      )}
    </>
  );
}
