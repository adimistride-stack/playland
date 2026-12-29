import { expect, test } from "vitest";
import { heure, lireFiltres } from "./historique";

test("l'adresse ne fait passer que des filtres connus", () => {
  const demande: Record<string, string> = { genre: "vente", etat: "drop", debut: "2026-12-29", fin: "hier", q: " V-2842 " };
  expect(lireFiltres((nom) => demande[nom] ?? "")).toEqual({
    genre: "vente",
    etat: "",
    debut: "2026-12-29",
    fin: "",
    recherche: "V-2842",
  });
});

test("l'heure seule le jour même, avec le jour sinon", () => {
  const maintenant = new Date("2026-12-29T12:00:00Z");
  expect(heure("2026-12-29T09:28:04Z", maintenant)).toBe("10:28:04");
  expect(heure("2026-12-25T09:28:04Z", maintenant)).toBe("25/12 10:28:04");
});
