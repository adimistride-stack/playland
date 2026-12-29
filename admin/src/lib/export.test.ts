import { expect, test } from "vitest";
import { csv } from "./export";

test("un fichier qu'Excel ouvre : accents, virgule décimale, guillemets doublés", () => {
  expect(csv([["Modèle", "Coût"], ['Chargeur "20 W" ; blanc', 1565.5], [null, -1]])).toBe(
    '\uFEFFModèle;Coût\r\n"Chargeur ""20 W"" ; blanc";1565,5\r\n;-1\r\n',
  );
});

test("une saisie ne devient jamais une formule", () => {
  expect(csv([["=1+1", "@x", "-2"]])).toBe("\uFEFF'=1+1;'@x;'-2\r\n");
});
