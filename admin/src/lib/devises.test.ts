import { createClient } from "@supabase/supabase-js";
import { expect, test } from "vitest";
import { lireDevises } from "./devises";

function serveurQuiRepond(statut: number, corps: unknown) {
  const appels: string[] = [];
  const client = createClient("http://serveur.test", "cle", {
    auth: { persistSession: false },
    global: {
      fetch: async (adresse) => {
        appels.push(decodeURIComponent(String(adresse)));
        return Response.json(corps, { status: statut });
      },
    },
  });
  return { client, appels };
}

test("lit les devises dans l'ordre des codes", async () => {
  const euro = { code: "EUR", libelle: "Euro", decimales: 2 };
  const { client, appels } = serveurQuiRepond(200, [euro]);

  expect(await lireDevises(client)).toEqual([euro]);
  expect(appels[0]).toContain("/rest/v1/devise");
  expect(appels[0]).toContain("order=code.asc");
});

test("signale un refus du serveur", async () => {
  const { client } = serveurQuiRepond(403, { message: "accès refusé" });

  await expect(lireDevises(client)).rejects.toThrow("accès refusé");
});
