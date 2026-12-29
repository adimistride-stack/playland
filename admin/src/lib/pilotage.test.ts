import { expect, test } from "vitest";
import { aujourdhui, evolution, grouper, lirePeriode, type LigneAnalyse } from "./pilotage";

const ligne = (jour: string, nom: string, ca: number) =>
  ({ jour, modele: nom, nom, quantite: 1, ca, benefice: ca / 2, sans_benefice: 0, sans_ca: 0 }) as LigneAnalyse;

test("le jour est celui de l'administrateur, pas celui du serveur", () => {
  expect(aujourdhui(new Date("2026-12-31T23:30:00Z"))).toBe("2027-01-01");
});

test("les périodes partent du lundi, du 1er, ou des dates demandées remises dans l'ordre", () => {
  const jour = "2026-12-29";
  expect(lirePeriode("semaine", "", "", jour).debut).toBe("2026-12-28");
  expect(lirePeriode("", "", "", jour)).toEqual({ periode: "mois", debut: "2026-12-01", fin: jour });
  expect(lirePeriode("dates", "2026-12-20", "2026-12-10", jour)).toMatchObject({ debut: "2026-12-10", fin: "2026-12-20" });
  expect(lirePeriode("dates", "2026-02-30", "2026-12-10", jour).periode).toBe("mois");
});

test("les ventes se regroupent, et un jour sans vente reste dans l'évolution", () => {
  const lignes = [ligne("2026-12-27", "a", 10), ligne("2026-12-29", "a", 5), ligne("2026-12-29", "b", 7)];
  expect(grouper(lignes, (l) => [l.modele, l.nom])[0]).toMatchObject({ id: "a", quantite: 2, ca: 15, benefice: 7.5 });
  expect(evolution(lignes, "2026-12-27", "2026-12-29").map(({ ca }) => ca)).toEqual([10, 0, 12]);
  expect(evolution(lignes, "2026-01-01", "2026-12-29")).toHaveLength(12);
});
