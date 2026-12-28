import type { Metadata } from "next";
import Link from "next/link";
import { exigerAdministrateur } from "@/lib/compte";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { listerVendeurs } from "@/lib/vendeurs";
import { Formulaire } from "./formulaire";
import { Gestion } from "./gestion";

export const metadata: Metadata = { title: "Vendeurs" };

export default async function Vendeurs() {
  const { client } = await exigerAdministrateur();
  const [vendeurs, points] = await Promise.all([listerVendeurs(client), lirePointsDeVente(client)]);
  return (
    <>
      <h1 className="text-2xl font-bold">Vendeurs</h1>
      {vendeurs.length === 0 ? (
        <p className="mt-4 text-muted-foreground">Aucun vendeur. Créez le premier ci-dessous.</p>
      ) : (
        <ul className="mt-4 max-w-3xl border-b">
          {vendeurs.map((vendeur) => (
            <li key={vendeur.id} className="grid gap-3 border-t py-4 sm:grid-cols-[1fr_auto] sm:items-start">
              <div className="min-w-0">
                <p className="font-semibold break-words">{vendeur.nom}</p>
                <p className="text-sm break-words text-muted-foreground">
                  {vendeur.point_de_vente ?? "Sans point de vente"}
                </p>
                <p className="text-sm break-words text-muted-foreground">
                  {[vendeur.telephone && `+${vendeur.telephone}`, vendeur.email].filter(Boolean).join(", ")}
                </p>
                {!vendeur.actif && <p className="mt-1 text-sm font-semibold">Compte désactivé</p>}
                {vendeur.actif && vendeur.mot_de_passe_provisoire && (
                  <p className="mt-1 text-sm">Mot de passe provisoire, pas encore changé</p>
                )}
              </div>
              <Gestion id={vendeur.id} nom={vendeur.nom} actif={vendeur.actif} />
            </li>
          ))}
        </ul>
      )}
      <h2 className="mt-10 mb-4 text-lg font-semibold">Nouveau vendeur</h2>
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
    </>
  );
}
