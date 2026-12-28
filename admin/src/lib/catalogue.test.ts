import { createClient } from "@supabase/supabase-js";
import { expect, test } from "vitest";
import { chercher, creerCategorie, enregistrerModele, rangerCategories, type Modele } from "./catalogue";

const saisie = {
  marque: "Apple",
  nom: "iPhone 15 128 Go Noir",
  categorie: "smartphones",
  suivi: "unite",
  description: "",
  codes: "",
};
const jpeg = new Blob([new Uint8Array([0xff, 0xd8, 0xff, 0xe0])], { type: "image/jpeg" });

/** Répond selon le début de l'appel, et garde les appels dans l'ordre. */
function serveurQuiRepond(reponses: Record<string, [statut: number, corps?: unknown]> = {}) {
  const appels: { appel: string; corps?: Record<string, unknown> }[] = [];
  const client = createClient("http://serveur.test", "cle", {
    auth: { persistSession: false },
    global: {
      fetch: async (adresse, options) => {
        const appel = `${options?.method} ${new URL(String(adresse)).pathname}`;
        appels.push({ appel, corps: typeof options?.body === "string" ? JSON.parse(options.body) : undefined });
        const reponse = Object.entries(reponses).find(([debut]) => appel.startsWith(debut))?.[1];
        const [statut, corps] = reponse ?? [200, {}];
        return Response.json(corps ?? null, { status: statut });
      },
    },
  });
  return { client, appels };
}

test("crée un modèle, un code-barres par ligne et sans répétition", async () => {
  const { client, appels } = serveurQuiRepond();

  expect(await enregistrerModele(client, null, { ...saisie, codes: "0194253000000\n 0194253000001,0194253000000 " }, null)).toBeNull();
  expect(appels).toEqual([
    {
      appel: "POST /rest/v1/rpc/enregistrer_modele",
      corps: { ...saisie, modele: null, photo: null, codes: ["0194253000000", "0194253000001"] },
    },
  ]);
});

test.each([
  { marque: "" },
  { nom: "" },
  { categorie: "" },
  { suivi: "" },
  { suivi: "autre" },
  { nom: "a".repeat(121) },
  { description: "a".repeat(501) },
  { codes: "123" },
  { codes: "code<script>" },
])("refuse %o sans appeler le serveur", async (defaut) => {
  const { client, appels } = serveurQuiRepond();

  expect(await enregistrerModele(client, null, { ...saisie, ...defaut }, null)).not.toBeNull();
  expect(appels).toEqual([]);
});

test("refuse un fichier qui n'est pas une photo", async () => {
  const { client, appels } = serveurQuiRepond();

  expect(await enregistrerModele(client, null, saisie, new Blob(["<svg/>"]))).toContain("photo");
  expect(appels).toEqual([]);
});

test.each([
  ["Key (code)=(0194253000000) already exists.", "code-barres 0194253000000"],
  ["Key (lower(btrim(marque)), lower(btrim(nom)))=(apple, x) already exists.", "existe déjà"],
])("explique le doublon %s et retire la photo déposée", async (details, message) => {
  const { client, appels } = serveurQuiRepond({ "POST /rest": [409, { code: "23505", message: "double", details }] });

  expect(await enregistrerModele(client, null, saisie, jpeg)).toContain(message);
  expect(appels.map(({ appel }) => appel.split("/")[0] + appel.split("/")[1])).toEqual([
    "POST storage",
    "POST rest",
    "DELETE storage",
  ]);
});

test("retire l'ancienne photo quand une nouvelle la remplace", async () => {
  const { client, appels } = serveurQuiRepond({ "GET /rest": [200, { id: "m", photo: "ancienne", codes: [] }] });

  expect(await enregistrerModele(client, "m", saisie, jpeg)).toBeNull();
  expect(appels.at(-1)?.corps).toEqual({ prefixes: ["ancienne"] });
});

test("range les sous-catégories sous leur catégorie principale", () => {
  const categories = [
    { id: "a", nom: "Accessoires", parent: null },
    { id: "c", nom: "Chargeurs", parent: "a" },
    { id: "s", nom: "Smartphones", parent: "t" },
    { id: "t", nom: "Téléphones", parent: null },
  ];

  expect(rangerCategories(categories).map(({ libelle }) => libelle)).toEqual([
    "Accessoires",
    "Accessoires / Chargeurs",
    "Téléphones",
    "Téléphones / Smartphones",
  ]);
});

test("explique une catégorie en double", async () => {
  const { client } = serveurQuiRepond({ "POST /rest": [409, { code: "23505", message: "double" }] });

  expect(await creerCategorie(client, "Chargeurs", "")).toContain("existe déjà");
});

test("cherche sans tenir compte des accents ni de l'ordre des mots", () => {
  const modeles = [
    { marque: "Tecno", nom: "Étui rouge", codes: ["123456"] },
    { marque: "Apple", nom: "iPhone 15", codes: [] },
  ] as unknown as Modele[];

  expect(chercher(modeles, "ETUI tecno")).toEqual([modeles[0]]);
  expect(chercher(modeles, "3456")).toEqual([modeles[0]]);
  expect(chercher(modeles, " ")).toHaveLength(2);
});
