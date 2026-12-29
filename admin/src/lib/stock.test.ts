import { createClient } from "@supabase/supabase-js";
import { expect, test } from "vitest";
import { choisirSeuil, filtrerStock, histoire, lignesStock, stockFaible, type StockModele } from "./stock";

const boutique = (point: string, disponible: number) => ({ point, nom: point, disponible, transit: 0, telephones: [] });
const modele = (nom: string, seuil: number | null, parente: string | null, ...points: ReturnType<typeof boutique>[]) =>
  ({ modele: nom, nom, categorie: `c-${nom}`, categorie_parente: parente, seuil, points }) as unknown as StockModele;
const stock = [
  modele("tel", 2, "appareils", boutique("douala", 1), boutique("dakar", 2)),
  modele("cable", null, null, boutique("dakar", 0)),
];

test("seule une boutique sous le seuil est signalée", () => {
  expect(stockFaible(stock)).toMatchObject([{ nom: "tel", boutique: "douala", disponible: 1, seuil: 2 }]);
});

test("le stock se filtre par boutique et par catégorie principale", () => {
  expect(filtrerStock(stock, { point: "douala" }).map(({ nom }) => nom)).toEqual(["tel"]);
  expect(filtrerStock(stock, { categorie: "appareils", point: "dakar" })[0].points).toHaveLength(1);
  expect(filtrerStock(stock, { categorie: "c-cable" })).toHaveLength(1);
});

test("un seuil illisible n'est pas envoyé, un seuil vide retire l'alerte", async () => {
  const envois: string[] = [];
  const serveur = createClient("http://serveur.test", "cle", {
    auth: { persistSession: false },
    global: {
      fetch: async (_, options) => {
        envois.push(String(options?.body));
        return new Response(null, { status: 204 });
      },
    },
  });
  expect(await choisirSeuil(serveur, "m", "0")).toContain("1 à 100 000");
  expect(await choisirSeuil(serveur, "m", " ")).toBeNull();
  expect(envois).toEqual(['{"modele":"m","seuil":null}']);
});

test("une ligne additionne les boutiques et dit son état", () => {
  expect(lignesStock(stock).map(({ disponible, etat }) => [disponible, etat])).toEqual([
    [3, "faible"],
    [0, "epuise"],
  ]);
});

test("l'histoire d'un téléphone cite la boutique, l'envoi et l'étiquette", () => {
  const passage = { reference: "TRF-0001", point: "Douala · Akwa" };
  const lue = histoire({
    statuts: [
      { statut: "en_stock", le: "b", ...passage },
      { statut: "en_transit", le: "a", ...passage },
    ],
    etiquette_le: "0",
  });
  expect(lue.map(({ texte }) => texte)).toEqual(["En stock à Akwa", "En transit · TRF-0001", "Étiquette créée"]);
});
