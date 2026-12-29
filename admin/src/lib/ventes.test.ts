import { createClient } from "@supabase/supabase-js";
import { expect, test } from "vitest";
import { lireVentesRefusees } from "./ventes";

test("une vente refusée garde le montant peut-être encaissé", async () => {
  const operation = (contenu: unknown) => ({
    id: "o1",
    faite_le: "2026-12-29T10:00:00Z",
    refus: "Le téléphone PL00000001 est déjà vendu.",
    contenu,
    auteur: { nom: "Awa", point: { devise: "XAF" } },
  });
  const corps = [
    operation({ articles: [{ code: "PL00000001", prix: 393600 }, { modele: "m", quantite: 2, prix: 6500 }] }),
    operation({}),
  ];
  const client = createClient("http://serveur.test", "cle", {
    auth: { persistSession: false },
    global: { fetch: async () => new Response(JSON.stringify(corps), { status: 200 }) },
  });
  const ventes = await lireVentesRefusees(client);
  expect(ventes.map(({ montant }) => montant)).toEqual([406600, 0]);
  expect(ventes[0]).toMatchObject({ vendeur: "Awa", devise: "XAF" });
});
