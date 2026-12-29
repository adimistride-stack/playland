import { expect, test } from "vitest";
import { lireEmail } from "./identifiant";

test("comprend un e-mail", () => {
  expect(lireEmail(" Admin@Playland.test ")).toBe("admin@playland.test");
});

test.each(["", "admin", "+237600000001"])("refuse %s", (saisie) => {
  expect(lireEmail(saisie)).toBeNull();
});
