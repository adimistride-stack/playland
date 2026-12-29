import type { Metadata } from "next";
import { boutiqueChoisie } from "@/lib/boutique";
import { exigerAdministrateur } from "@/lib/compte";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { consulterStock } from "@/lib/stock";
import { FormulaireTransfert } from "./formulaire";

export const metadata: Metadata = { title: "Nouveau transfert" };

export default async function Transfert({ searchParams }: PageProps<"/stock/transfert">) {
  const { client } = await exigerAdministrateur();
  const { code, modele } = await searchParams;
  const [points, stock, choisie] = await Promise.all([
    lirePointsDeVente(client),
    consulterStock(client),
    boutiqueChoisie(),
  ]);
  const articles = stock.flatMap((m) =>
    m.points.map((p) => ({
      point: p.point,
      modele: m.modele,
      nom: [m.nom, m.description].filter(Boolean).join(" · "),
      parUnite: m.par_unite,
      disponible: p.disponible,
      codes: p.telephones.map((t) => t.code),
    })),
  );
  // Venu d'un téléphone ou d'un produit, on part de la boutique qui l'a.
  const origine =
    articles.find((a) => a.codes.includes(String(code)))?.point ??
    articles.find((a) => a.modele === modele && a.disponible > 0 && (!choisie || a.point === choisie))?.point ??
    choisie ??
    "";
  return (
    <>
      <h1 className="text-[1.625rem] leading-tight font-bold">Nouveau transfert</h1>
      <FormulaireTransfert
        points={points.map(({ id, nom }) => ({ code: id, nom }))}
        articles={articles.filter((a) => a.disponible > 0)}
        origine={origine}
        code={typeof code === "string" ? code : ""}
        modele={typeof modele === "string" ? modele : ""}
      />
    </>
  );
}
