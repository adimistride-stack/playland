import { createClient } from "@supabase/supabase-js";
import { expect, test } from "vitest";
import {
  aujourdhui,
  corrigerCouts,
  ecrireJour,
  enregistrerEnvoi,
  fairePartir,
  lireATraiter,
  lireSaisie,
  lireTout,
  scannerDepart,
  traiterSignalement,
  type Saisie,
} from "./envois";

const DEVISES = [
  { code: "EUR", libelle: "Euro", decimales: 2 },
  { code: "XAF", libelle: "Franc CFA (BEAC)", decimales: 0 },
];

function serveurQuiRepond(statut: number, corps: unknown = null) {
  const envois: unknown[] = [];
  const client = createClient("http://serveur.test", "cle", {
    auth: { persistSession: false },
    global: {
      fetch: async (_, options) => {
        envois.push(JSON.parse(String(options?.body)));
        return new Response(corps === null ? null : JSON.stringify(corps), { status: statut });
      },
    },
  });
  return { client, envois };
}

const saisie = (modifs: Partial<Saisie> = {}): Saisie => ({
  reference: "E1",
  point: "p1",
  date: "2026-12-28",
  lignes: [
    { modele: "m1", quantite: "2", prix: "1 299,90", devise: "EUR" },
    { modele: "m2", quantite: "20", prix: "5000", devise: "XAF" },
  ],
  frais: [
    { nature: "transport", montant: "100", devise: "EUR" },
    { nature: "douane", montant: "", devise: "EUR" },
    { nature: "autres", montant: "0,00", devise: "EUR" },
  ],
  ...modifs,
});
const ligne = { modele: "m1", quantite: "2", prix: "10", devise: "EUR" };

test("lit les lignes et les frais du formulaire", () => {
  const formulaire = new FormData();
  for (const [nom, valeur] of [
    ["reference", " E1 "],
    ["point", "p1"],
    ["date", "2026-12-28"],
    ["modele", "m1"],
    ["quantite", "2"],
    ["prix", "10"],
    ["devise", "EUR"],
    ["modele", "m2"],
    ["quantite", "3"],
    ["prix", "20"],
    ["devise", "XAF"],
    ["douane", "50"],
    ["devise-douane", "XAF"],
  ]) {
    formulaire.append(nom, valeur);
  }
  const lue = lireSaisie(formulaire);
  expect(lue.reference).toBe("E1");
  expect(lue.lignes).toEqual([ligne, { modele: "m2", quantite: "3", prix: "20", devise: "XAF" }]);
  expect(lue.frais[1]).toEqual({ nature: "douane", montant: "50", devise: "XAF" });
});

test("envoie les montants sans perdre de précision, et laisse de côté les frais vides", async () => {
  const { client, envois } = serveurQuiRepond(200, "e1");

  expect(await enregistrerEnvoi(client, null, saisie(), DEVISES)).toEqual({ id: "e1" });
  expect(envois).toEqual([
    {
      envoi: null,
      reference: "E1",
      point_de_vente: "p1",
      date_envoi: "2026-12-28",
      lignes: [
        { modele: "m1", quantite: 2, prix: "1299.90", devise: "EUR" },
        { modele: "m2", quantite: 20, prix: "5000", devise: "XAF" },
      ],
      frais: [{ nature: "transport", montant: "100", devise: "EUR" }],
    },
  ]);
});

test.each<[string, Partial<Saisie>, RegExp]>([
  ["sans point de vente", { point: "" }, /point de vente/],
  ["sans date", { date: "" }, /date/],
  ["sans ligne", { lignes: [] }, /au moins un modèle/],
  ["sans modèle", { lignes: [{ ...ligne, modele: "" }] }, /Ligne 1/],
  ["avec une quantité nulle", { lignes: [{ ...ligne, quantite: "0" }] }, /quantité/],
  ["avec une quantité à virgule", { lignes: [{ ...ligne, quantite: "1,5" }] }, /quantité/],
  ["avec deux fois le même modèle", { lignes: [ligne, ligne] }, /Ligne 2 .* déjà/],
  ["sans prix d'achat", { lignes: [{ ...ligne, prix: "" }] }, /prix d'achat/],
  ["avec des centimes en FCFA", { lignes: [{ ...ligne, prix: "10,5", devise: "XAF" }] }, /XAF/],
  ["avec un frais illisible", { frais: [{ nature: "douane", montant: "abc", devise: "EUR" }] }, /Douane/],
])("refuse un envoi %s sans appeler le serveur", async (_, modifs, message) => {
  const { client, envois } = serveurQuiRepond(200, "e1");

  expect(await enregistrerEnvoi(client, null, saisie(modifs), DEVISES)).toEqual({ erreur: expect.stringMatching(message) });
  expect(envois).toEqual([]);
});

test("explique les refus de la base et tait les autres erreurs", async () => {
  const refus = { code: "P0001", message: "Taux de change à saisir : USD." };
  expect(await fairePartir(serveurQuiRepond(400, refus).client, "e1")).toBe(refus.message);
  expect(await corrigerCouts(serveurQuiRepond(400, refus).client, "e1", saisie(), DEVISES)).toBe(refus.message);
  const panne = { code: "XX000", message: "détail interne" };
  expect(await fairePartir(serveurQuiRepond(500, panne).client, "e1")).toMatch(/Réessayez/);
  const double = serveurQuiRepond(409, { code: "23505", message: "duplicate" });
  expect(await enregistrerEnvoi(double.client, null, saisie(), DEVISES)).toEqual({ erreur: expect.stringMatching(/« E1 »/) });
});

test("scanne une étiquette, avec un modèle si elle n'en a pas", async () => {
  const { client, envois } = serveurQuiRepond(200, { modele_scanne: "m1", deja: false });

  expect(await scannerDepart(client, "e1", " plabcd1234\n", "")).toEqual({ code: "PLABCD1234", modele: "m1", deja: false });
  await scannerDepart(client, "e1", "PLABCD1234", "m2");
  expect(envois).toEqual([
    { envoi: "e1", code: "PLABCD1234", modele: null },
    { envoi: "e1", code: "PLABCD1234", modele: "m2" },
  ]);
  expect(await scannerDepart(client, "e1", "  ", "")).toEqual({ erreur: expect.stringMatching(/Scannez/) });
  expect(envois).toHaveLength(2);
});

test("lit une liste plus longue que la limite du serveur", async () => {
  const source = Array.from({ length: 2300 }, (_, rang) => rang);
  expect(await lireTout(async (de, a) => ({ data: source.slice(de, a + 1), error: null }))).toEqual(source);
  await expect(lireTout(async () => ({ data: null, error: { message: "refus" } }))).rejects.toThrow("refus");
});

test("donne les dates de l'administrateur", () => {
  expect(aujourdhui(new Date("2026-12-28T23:30:00Z"))).toBe("2026-12-29");
  expect(ecrireJour("2026-12-28")).toBe("28 déc. 2026");
});

test("un signalement se rattache, se classe ou complète l'envoi", async () => {
  const { client, envois } = serveurQuiRepond(204);
  const reconnu = { modele: "m1", quantite: "", prix: "", devise: "EUR" };
  expect(await traiterSignalement(client, "s1", { ...reconnu, modele: "" }, DEVISES)).toContain("Choisissez le modèle");
  expect(await traiterSignalement(client, "s1", { ...reconnu, quantite: "0", prix: "10" }, DEVISES)).toContain("1 à 9999");
  expect(await traiterSignalement(client, "s1", { ...reconnu, quantite: "3" }, DEVISES)).toContain("prix d'achat");
  expect(envois).toEqual([]);
  expect(await traiterSignalement(client, "s1", reconnu, DEVISES)).toBeNull();
  expect(await traiterSignalement(client, "s1", { ...reconnu, quantite: "3", prix: "10,5" }, DEVISES)).toBeNull();
  expect(await traiterSignalement(client, "s1", null, DEVISES)).toBeNull();
  const vide = { signalement: "s1", modele: null, quantite: null, prix: null, devise: null };
  expect(envois).toEqual([
    { ...vide, modele: "m1" },
    { ...vide, modele: "m1", quantite: 3, prix: "10.5", devise: "EUR" },
    vide,
  ]);
});

test("les réceptions à traiter regroupent manquants et signalements", async () => {
  const envoi = (id: string) => ({ envoi: { id, reference: id.toUpperCase() } });
  const client = createClient("http://serveur.test", "cle", {
    auth: { persistSession: false },
    global: {
      fetch: async (adresse) =>
        new Response(JSON.stringify(String(adresse).includes("/unite") ? [envoi("b"), envoi("b")] : [envoi("a"), envoi("b")])),
    },
  });
  expect(await lireATraiter(client)).toEqual([
    { id: "a", reference: "A", manquants: 0, signalements: 1 },
    { id: "b", reference: "B", manquants: 2, signalements: 1 },
  ]);
});
