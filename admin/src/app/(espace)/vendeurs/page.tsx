import type { Metadata } from "next";
import Link from "next/link";
import { exigerAdministrateur } from "@/lib/compte";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { listerVendeurs } from "@/lib/vendeurs";
import { AvecFormulaire, Carte, Cartes, Panneau } from "../panneau";
import { Formulaire } from "./formulaire";
import { Gestion } from "./gestion";

export const metadata: Metadata = { title: "Vendeurs" };

export default async function Vendeurs() {
  const { client } = await exigerAdministrateur();
  const [vendeurs, points] = await Promise.all([listerVendeurs(client), lirePointsDeVente(client)]);
  return (
    <>
      <h1 className="text-2xl font-bold">Vendeurs</h1>
      <AvecFormulaire>
        {vendeurs.length === 0 ? (
          <p className="text-muted-foreground">Aucun vendeur. Créez le premier avec le formulaire.</p>
        ) : (
          <Cartes>
            {vendeurs.map((vendeur) => (
              <Carte key={vendeur.id}>
                <div className="flex justify-between gap-4">
                  <div className="min-w-0">
                    <p className="font-semibold break-words">{vendeur.nom}</p>
                    <p className="text-sm break-words text-muted-foreground">
                      {vendeur.point_de_vente ?? "Sans point de vente"}
                    </p>
                  </div>
                  <div className="min-w-0 text-right text-sm">
                    {vendeur.telephone && <p>+{vendeur.telephone}</p>}
                    {vendeur.email && <p className="break-all">{vendeur.email}</p>}
                    <p className={vendeur.actif ? "text-muted-foreground" : "font-semibold"}>
                      {!vendeur.actif
                        ? "Compte désactivé"
                        : vendeur.mot_de_passe_provisoire
                          ? "Mot de passe provisoire"
                          : "Compte actif"}
                    </p>
                  </div>
                </div>
                <Gestion id={vendeur.id} nom={vendeur.nom} actif={vendeur.actif} />
              </Carte>
            ))}
          </Cartes>
        )}
        <Panneau titre="Nouveau vendeur">
          {points.length === 0 ? (
            <p>
              Un vendeur travaille dans un point de vente.{" "}
              <Link href="/points-de-vente" className="font-semibold underline underline-offset-4">
                Créez d&apos;abord un point de vente
              </Link>
              .
            </p>
          ) : (
            <Formulaire points={points.map(({ id, nom, ville }) => ({ code: id, nom: `${nom}, ${ville}` }))} />
          )}
        </Panneau>
      </AvecFormulaire>
    </>
  );
}
