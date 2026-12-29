import { expect, test } from "vitest";
import { choixEcart, totaliserPertes, type Ecart, type Pertes } from "./cas";

const ecart = (attendu: number, compte: number, code: string | null, statut: string | null) =>
  choixEcart({ attendu, compte, code, statut } as Ecart).map(({ code: choix }) => choix);

test("un manque se compte en perte ou en vol, un surplus ne revient en stock que s'il était perdu", () => {
  expect(ecart(1, 0, "PL1", "en_stock")).toEqual(["perte", "vol", "erreur"]);
  expect(ecart(0, 1, "PL1", "perdu")).toEqual(["corrige", "erreur"]);
  expect(ecart(0, 1, "PL1", "vendu")).toEqual(["erreur"]);
  expect(ecart(0, 1, "PL1", null)).toEqual(["erreur"]);
  expect(ecart(2, 5, null, null)).toEqual(["corrige", "erreur"]);
});

test("une perte sans coût connu est signalée, pas comptée à zéro en silence", () => {
  const pertes = [{ cout: 400, quantite: 1 }, { cout: null, quantite: 3 }] as Pertes["pertes"];
  expect(totaliserPertes(pertes)).toEqual({ cout: 400, inconnus: 3 });
});
