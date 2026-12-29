import { expect, test } from "vitest";
import { lireCopie, lireModele } from "./ajout";

test("le modèle se sépare de la capacité et des notes", () => {
  expect(lireModele("XS DE 64GB  55K JE TAKE")).toEqual({ marque: "Apple", nom: "iPhone XS 64GB", reste: "55K JE TAKE" });
  expect(lireModele("13DE 256GB").nom).toBe("iPhone 13 256GB");
  expect(lireModele("11 PRO MAX DE 256GB").nom).toBe("iPhone 11 PRO MAX 256GB");
  expect(lireModele("Samsung A54 128 Go")).toMatchObject({ marque: "Samsung", nom: "A54 128GB" });
});

test("le tableau du client se lit sans titres, les vendus écartés", () => {
  const { appareils, vendus } = lireCopie(
    "XR DE 64GB\tBAT 100%\t\tD8\tPROPRE\n11 de 128GB 70EU ROUGE\tBAT 85%\tVENDU\n\nModèle\tBatterie",
  );
  expect(vendus).toBe(1);
  expect(appareils).toEqual([{ marque: "Apple", nom: "iPhone XR 64GB", batterie: 100, etat: "PROPRE", remarque: "D8" }]);
});
