import type { Metadata } from "next";
import Form from "next/form";
import Link from "next/link";
import { Button } from "@/components/ui/button";
import { lireCategories, rangerCategories } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { ecrireDate } from "@/lib/prix";
import { chercherTelephone, consulterStock, filtrerStock, stockFaible, STATUTS_TELEPHONE } from "@/lib/stock";
import { Liste, Texte } from "../champs";
import { Carte, Cartes, Panneau } from "../panneau";
import { Actualiser } from "./actualiser";
import { StockFaible } from "./faible";

export const metadata: Metadata = { title: "Stock" };

export default async function Stock({ searchParams }: PageProps<"/stock">) {
  const { client } = await exigerAdministrateur();
  const demande = await searchParams;
  const lire = (nom: string) => (typeof demande[nom] === "string" ? (demande[nom] as string) : "");
  const [q, point, categorie] = [lire("q").trim(), lire("point"), lire("categorie")];
  const [stock, points, categories, telephones] = await Promise.all([
    consulterStock(client),
    lirePointsDeVente(client),
    lireCategories(client),
    q ? chercherTelephone(client, q) : [],
  ]);
  const montres = filtrerStock(stock, { point, categorie });
  return (
    <>
      <Actualiser />
      <h1 className="text-2xl font-bold">Stock</h1>
      {/* La clé remet les champs à ce que dit l'adresse. */}
      <Form
        key={`${q}-${point}-${categorie}`}
        action="/stock"
        role="search"
        className="mt-4 flex flex-wrap items-end gap-3 *:w-full sm:*:w-64"
      >
        <Texte
          nom="q"
          libelle="Code de l'étiquette ou IMEI"
          type="search"
          valeur={q}
          required={false}
          minLength={4}
          autoComplete="off"
        />
        <Liste
          nom="point"
          libelle="Point de vente"
          vide="Tous"
          valeur={point}
          choix={points.map(({ id, nom }) => ({ code: id, nom }))}
        />
        <Liste
          nom="categorie"
          libelle="Catégorie"
          vide="Toutes"
          valeur={categorie}
          choix={rangerCategories(categories).map(({ id, libelle }) => ({ code: id, nom: libelle }))}
        />
        <Button type="submit" variant="outline" className="h-10 px-4 sm:w-auto! md:h-9">
          Afficher
        </Button>
      </Form>
      {q && (
        <Panneau titre="Téléphones trouvés" className="mt-4">
          {telephones.length === 0 ? (
            <p>Aucun téléphone pour « {q} ». Donnez au moins 4 caractères du code ou de l&apos;IMEI.</p>
          ) : (
            <Cartes>
              {telephones.map((t) => (
                <Carte key={t.code}>
                  <div>
                    <p className="font-semibold break-words">{t.modele}</p>
                    <p className="text-sm break-words text-muted-foreground">
                      {[t.code, ...t.imeis.map((imei) => `IMEI ${imei}`)].join(", ")}
                    </p>
                    <p className="text-sm break-words">
                      <span className="font-semibold">{STATUTS_TELEPHONE[t.statut]}</span>, {t.point},{" "}
                      <Link href={`/envois/${t.envoi}`} className="underline underline-offset-4">
                        {t.reference}
                      </Link>
                    </p>
                  </div>
                  <ol className="text-sm text-muted-foreground">
                    {t.statuts.map(({ statut, le }, rang) => (
                      <li key={rang}>
                        {STATUTS_TELEPHONE[statut]} le {ecrireDate(le)}
                      </li>
                    ))}
                  </ol>
                </Carte>
              ))}
            </Cartes>
          )}
        </Panneau>
      )}
      <StockFaible alertes={stockFaible(montres)} />
      <div className="mt-4">
        {montres.length === 0 ? (
          <p className="text-muted-foreground">
            {stock.length === 0 ? "Aucune marchandise reçue pour l'instant." : "Aucun modèle pour ce choix."}
          </p>
        ) : (
          <Cartes>
            {montres.map(({ modele, nom, categorie_nom, par_unite, seuil, points: boutiques }) => (
              <Carte key={modele}>
                <div className="flex items-start justify-between gap-3">
                  <div className="min-w-0">
                    <Link href={`/catalogue/${modele}`} className="font-semibold break-words hover:underline">
                      {nom}
                    </Link>
                    <p className="text-sm break-words text-muted-foreground">{categorie_nom}</p>
                  </div>
                  <span className="text-2xl font-bold">
                    {boutiques.reduce((total, { disponible }) => total + disponible, 0)}
                  </span>
                </div>
                <ul className="divide-y border-t text-sm">
                  {boutiques.map((boutique) => (
                    <li key={boutique.point} className="py-2 last:pb-0">
                      <p className="flex justify-between gap-3">
                        <span className="min-w-0 break-words">{boutique.nom}</span>
                        <span
                          className={
                            seuil !== null && boutique.disponible < seuil
                              ? "font-semibold text-destructive"
                              : "font-semibold"
                          }
                        >
                          {boutique.disponible}
                        </span>
                      </p>
                      {par_unite && boutique.telephones.length > 0 && (
                        <details>
                          <summary className="cursor-pointer py-1 text-muted-foreground">
                            Téléphones disponibles
                          </summary>
                          <ul>
                            {boutique.telephones.map(({ code, imeis }) => (
                              <li key={code} className="break-words">
                                <Link href={`/stock?q=${code}`} className="underline underline-offset-4">
                                  {code}
                                </Link>
                                {imeis.map((imei) => `, IMEI ${imei}`)}
                              </li>
                            ))}
                          </ul>
                        </details>
                      )}
                    </li>
                  ))}
                </ul>
              </Carte>
            ))}
          </Cartes>
        )}
      </div>
    </>
  );
}
