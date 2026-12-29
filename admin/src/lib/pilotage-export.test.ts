import { expect, test } from "vitest";
import { classeur } from "./pilotage-export";

test("le classeur est une archive Excel qui contient chaque feuille", () => {
  const octets = classeur([{ nom: "Synthèse", rangees: [["Point de vente", "CA"], ["A & B", 12]] }]);
  expect(octets.subarray(0, 4).toString("latin1")).toBe("PK\x03\x04");
  const texte = octets.toString("utf8");
  expect(texte).toContain('<sheet name="Synthèse"');
  expect(texte).toContain("<t>A &amp; B</t>");
  expect(texte).toContain("<c><v>12</v></c>");
  // La fin de l'archive annonce les cinq fichiers.
  expect(octets.readUInt16LE(octets.length - 12)).toBe(5);
});
