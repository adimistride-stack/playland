import { createClient } from "@supabase/supabase-js";
import { expect, test } from "vitest";
import { activerVendeur, creerVendeur, motDePasseProvisoire, reinitialiserMotDePasse } from "./vendeurs";

const ID = "00000000-0000-4000-8000-00000000000b";
const saisie = { nom: "Awa", telephone: "+237 6 00 00 00 02", email: "", pointDeVente: "boutique" };

/** Répond selon la fin de l'adresse, et garde les appels dans l'ordre. */
function serveurQuiRepond(reponses: Record<string, [statut: number, corps?: unknown]> = {}) {
  const appels: { appel: string; corps?: Record<string, unknown> }[] = [];
  const client = createClient("http://serveur.test", "cle", {
    auth: { persistSession: false },
    global: {
      fetch: async (adresse, options) => {
        const appel = `${options?.method} ${String(adresse).split("/").at(-1)}`;
        appels.push({ appel, corps: options?.body ? JSON.parse(String(options.body)) : undefined });
        const [statut, corps] = reponses[appel] ?? [200, { id: ID }];
        return Response.json(corps ?? null, { status: statut });
      },
    },
  });
  return { client, comptes: client.auth.admin, appels };
}

test("crée le compte, puis le vendeur rattaché à son point de vente", async () => {
  const { client, comptes, appels } = serveurQuiRepond();

  const resultat = await creerVendeur(client, comptes, { ...saisie, email: "Awa@Playland.test" });

  expect(appels.map(({ appel }) => appel)).toEqual(["POST users", "POST creer_vendeur"]);
  expect(appels[0].corps).toMatchObject({ phone: "237600000002", email: "awa@playland.test", phone_confirm: true });
  expect(resultat).toEqual({ motDePasse: appels[0].corps?.password });
  expect(appels[1].corps).toEqual({ compte: ID, nom: "Awa", point_de_vente: "boutique" });
});

test.each([
  { nom: "" },
  { nom: "a".repeat(81) },
  { pointDeVente: "" },
  { telephone: "" },
  { telephone: "600000002" },
  { telephone: "awa@playland.test" },
  { email: "awa" },
  { email: "+237600000002" },
])("refuse %o sans appeler le serveur", async (defaut) => {
  const { client, comptes, appels } = serveurQuiRepond();

  expect(await creerVendeur(client, comptes, { ...saisie, ...defaut })).toHaveProperty("erreur");
  expect(appels).toEqual([]);
});

test("explique un numéro déjà pris", async () => {
  const { client, comptes } = serveurQuiRepond({ "POST users": [422, { error_code: "phone_exists", msg: "pris" }] });

  expect(await creerVendeur(client, comptes, saisie)).toEqual({ erreur: expect.stringContaining("numéro est déjà") });
});

test("retire le compte si le vendeur n'a pas pu être enregistré", async () => {
  const { client, comptes, appels } = serveurQuiRepond({ "POST creer_vendeur": [403, { message: "refus" }] });

  expect(await creerVendeur(client, comptes, saisie)).toHaveProperty("erreur");
  expect(appels.at(-1)?.appel).toBe(`DELETE ${ID}`);
});

test("change le mot de passe avant d'imposer d'en choisir un autre", async () => {
  const { client, comptes, appels } = serveurQuiRepond({ "POST lister_vendeurs": [200, [{ id: ID }]] });

  const resultat = await reinitialiserMotDePasse(client, comptes, ID);

  expect(appels.map(({ appel }) => appel)).toEqual([
    "POST lister_vendeurs",
    `PUT ${ID}`,
    "POST imposer_changement_mot_de_passe",
  ]);
  expect(resultat).toEqual({ motDePasse: appels[1].corps?.password });
});

test("ne touche jamais au mot de passe d'un compte qui n'est pas un vendeur", async () => {
  const { client, comptes, appels } = serveurQuiRepond({ "POST lister_vendeurs": [200, []] });

  expect(await reinitialiserMotDePasse(client, comptes, ID)).toHaveProperty("erreur");
  expect(appels).toHaveLength(1);
});

test("signale une désactivation refusée", async () => {
  const { client } = serveurQuiRepond({ "POST activer_vendeur": [403, { message: "refus" }] });

  expect(await activerVendeur(client, ID, false)).not.toBeNull();
});

test("le mot de passe provisoire se recopie sans hésiter et change à chaque fois", () => {
  expect(motDePasseProvisoire()).toMatch(/^[a-hjkmnp-z2-9]{10}$/);
  expect(motDePasseProvisoire()).not.toBe(motDePasseProvisoire());
});
