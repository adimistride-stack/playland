import { expect, test } from "vitest";
import { benefice, telephoneVide, versTelephone } from "./article";

const DEVISES = { achat: "EUR", vente: "XAF" };

test("le bénéfice compte la part des frais et convertit le prix de vente", () => {
  const lu = benefice({ achat: 500, vente: 655_957 }, { frais: 60, valeur: 1000 }, DEVISES, { XAF: 655.957 });
  expect(lu).toEqual({ gain: 470, revient: 530, pourcent: 89 });
});

test("sans prix ou sans taux, pas de bénéfice", () => {
  expect(benefice({ achat: null, vente: 1 }, { frais: 0, valeur: 0 }, DEVISES, { XAF: 655.957 })).toBeNull();
  expect(benefice({ achat: 1, vente: 1 }, { frais: 0, valeur: 1 }, DEVISES, {})).toBeNull();
});

test("un téléphone saisi part avec ses prix et son état", () => {
  const lu = versTelephone({ ...telephoneVide(0, "500", "450 000"), ecran: "rayé", batterie: "81" }, DEVISES);
  expect(lu.prix_vente).toBe(450000);
  expect(lu.prix_achat).toBe(500);
  expect(lu.batterie).toBe(81);
  expect(lu.etat).toBe("Écran rayé");
});
