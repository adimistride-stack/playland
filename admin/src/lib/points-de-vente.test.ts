import { createClient } from "@supabase/supabase-js";
import { expect, test } from "vitest";
import { PAYS } from "./pays";
import { creerPointDeVente, lireSaisie } from "./points-de-vente";

const saisie = { nom: "Akwa", ville: "Douala", pays: "CM", devise: "XAF" };

function serveurQuiRepond(statut: number, corps: unknown) {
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

test("enregistre la saisie sans les espaces autour", async () => {
  const formulaire = new FormData();
  Object.entries(saisie).forEach(([nom, valeur]) => formulaire.set(nom, ` ${valeur} `));
  const { client, envois } = serveurQuiRepond(201, null);

  expect(await creerPointDeVente(client, lireSaisie(formulaire))).toBeNull();
  expect(envois).toEqual([saisie]);
});

test.each([{ nom: "" }, { ville: "" }, { devise: "" }, { pays: "" }, { pays: "XX" }, { nom: "a".repeat(81) }])(
  "refuse %o sans appeler le serveur",
  async (defaut) => {
    const { client, envois } = serveurQuiRepond(201, null);

    expect(await creerPointDeVente(client, { ...saisie, ...defaut })).not.toBeNull();
    expect(envois).toEqual([]);
  },
);

test("explique un nom déjà pris", async () => {
  const { client } = serveurQuiRepond(409, { code: "23505", message: "duplicate key" });

  expect(await creerPointDeVente(client, saisie)).toContain("s'appelle déjà");
});

test("chaque pays a un nom en français", () => {
  expect(PAYS.find(({ code }) => code === "CM")?.nom).toBe("Cameroun");
  expect(PAYS.filter(({ code, nom }) => code === nom)).toEqual([]);
});
