import { expect, test } from "vitest";
import { lireIdentifiant } from "./identifiant";

test.each([
  [" Admin@Playland.test ", { email: "admin@playland.test" }],
  ["+237 6 00 00 00 01", { phone: "237600000001" }],
  ["00237600000001", { phone: "237600000001" }],
  ["+33 (0)6.00.00-00.01", { phone: "33600000001" }],
])("comprend %s", (saisie, attendu) => {
  expect(lireIdentifiant(saisie)).toEqual(attendu);
});

test.each(["", "600000001", "0600000001", "+0237600000001", "admin"])("refuse %s", (saisie) => {
  expect(lireIdentifiant(saisie)).toBeNull();
});
