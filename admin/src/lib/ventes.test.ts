import { createClient } from "@supabase/supabase-js";
import { expect, test } from "vitest";
import { choisirDelaiAnnulation, etatDe, lireVente, lireVentesRefusees, repondrePrix, type Vente } from "./ventes";

const serveur = (statut: number, corps: unknown) =>
  createClient("http://serveur.test", "cle", {
    auth: { persistSession: false },
    global: { fetch: async () => new Response(JSON.stringify(corps), { status: statut }) },
  });

test("une vente refusée garde le montant peut-être encaissé", async () => {
  const refusee = (articles: unknown[]) => ({
    id: "o1",
    faite_le: "2026-12-29T10:00:00Z",
    refus: "Le téléphone PL00000001 est déjà vendu.",
    vendeur: "Awa",
    devise: "XAF",
    articles,
    conflits: [],
  });
  const ventes = await lireVentesRefusees(
    serveur(200, [
      refusee([{ code: "PL00000001", prix: 393600 }, { modele: "m", quantite: 2, prix: 6500 }]),
      refusee([]),
    ]),
  );
  expect(ventes.map(({ montant }) => montant)).toEqual([406600, 0]);
  expect(ventes[0]).toMatchObject({ vendeur: "Awa", devise: "XAF" });
});

test("le motif de la base s'affiche, pas une erreur technique", async () => {
  const refus = serveur(400, { code: "P0001", message: "Ce prix a déjà reçu une réponse." });
  expect(await repondrePrix(refus, "l1", true, "")).toBe("Ce prix a déjà reçu une réponse.");
  const panne = serveur(500, { code: "XX000", message: "boom" });
  expect(await repondrePrix(panne, "l1", true, "")).toBe("L'enregistrement a échoué. Réessayez.");
});

test("le délai est un nombre de minutes d'une journée au plus", async () => {
  for (const saisie of ["", "1441", "-1", "30 min"]) {
    expect(await choisirDelaiAnnulation(serveur(200, null), saisie)).toMatch("0 à 1440");
  }
  expect(await choisirDelaiAnnulation(serveur(200, null), " 45 ")).toBeNull();
});

test("l'état d'une vente suit ses prix négociés", () => {
  const vente = (annulee_le: string | null, ...lignes: [number | null, string | null][]) =>
    etatDe({ annulee_le, lignes: lignes.map(([prix_affiche, decision]) => ({ prix_affiche, decision })) } as Vente)[0];
  expect(vente(null, [null, null])).toBe("Validée");
  expect(vente(null, [10, "conteste"], [10, null])).toBe("Prix à confirmer");
  expect(vente(null, [10, "confirme"], [10, "conteste"])).toBe("Prix contesté");
  expect(vente("2026-12-29T10:00:00Z", [10, null])).toBe("Annulée");
});

test("une adresse mal formée ne trouve aucune vente", async () => {
  expect(await lireVente(serveur(500, {}), "nouvelle")).toBeNull();
});
