import { createClient } from "@supabase/supabase-js";
import { expect, test } from "vitest";
import { ecrireDate, ecrireMontant, fixerPrix, fixerTaux, lireNombre } from "./prix";

const EUR = { code: "EUR", libelle: "Euro", decimales: 2 };
const XAF = { code: "XAF", libelle: "Franc CFA (BEAC)", decimales: 0 };

function serveurQuiRepond(statut: number, corps: unknown = null) {
  const envois: unknown[] = [];
  const client = createClient("http://serveur.test", "cle", {
    auth: { persistSession: false },
    global: {
      fetch: async (_, options) => {
        envois.push(JSON.parse(String(options?.body)));
        return new Response(corps ? JSON.stringify(corps) : null, { status: statut });
      },
    },
  });
  return { client, envois };
}

test.each([
  ["1 299,90", 2, "1299.90"],
  ["1\u202f299,9", 2, "1299.9"],
  ["600000", 0, "600000"],
  ["655,957", 6, "655.957"],
])("lit %s", (saisie, decimales, attendu) => {
  expect(lireNombre(saisie, decimales)).toBe(attendu);
});

test.each([
  ["", 2],
  ["0", 2],
  ["0,00", 2],
  ["-5", 2],
  ["abc", 2],
  ["1e5", 2],
  ["1,2,3", 2],
  ["600.000", 0],
  ["1.299", 2],
  ["123456789012", 2],
])("refuse %s avec %i décimales", (saisie, decimales) => {
  expect(lireNombre(saisie, decimales)).toBeNull();
});

test("écrit les montants avec les décimales de leur devise", () => {
  const simple = (texte: string) => texte.replace(/\s/g, " ");
  expect(simple(ecrireMontant(600000, "XAF", [EUR, XAF]))).toBe("600 000 FCFA");
  expect(simple(ecrireMontant(1299.9, "EUR", [EUR, XAF]))).toBe("1 299,90 EUR");
});

test("écrit la date à l'heure de l'administrateur", () => {
  expect(ecrireDate("2026-12-28T23:30:00Z")).toContain("29 déc. 2026");
});

test("envoie le prix sans perdre de précision", async () => {
  const { client, envois } = serveurQuiRepond(204);

  expect(await fixerPrix(client, "m1", "1 299,90", EUR)).toBeNull();
  expect(envois).toEqual([{ modele: "m1", montant: "1299.90", devise: "EUR" }]);
});

test("refuse un prix ou une devise invalide sans appeler le serveur", async () => {
  const { client, envois } = serveurQuiRepond(204);

  expect(await fixerPrix(client, "m1", "100,50", XAF)).toMatch(/sans décimales/);
  expect(await fixerPrix(client, "m1", "100", undefined)).toMatch(/devise/);
  expect(await fixerTaux(client, "USD", "0")).toMatch(/positif/);
  expect(envois).toEqual([]);
});

test("signale un refus du serveur", async () => {
  const { client } = serveurQuiRepond(400, { code: "23503", message: "refus" });

  expect(await fixerPrix(client, "m1", "10", EUR)).toMatch(/Réessayez/);
  expect(await fixerTaux(client, "USD", "1,08")).toMatch(/Réessayez/);
});
