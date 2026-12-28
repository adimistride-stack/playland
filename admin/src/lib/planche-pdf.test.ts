import { readFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { expect, test } from "vitest";
import { prepareZXingModule, readBarcodes } from "zxing-wasm/reader";
import { FORMATS } from "./formats-etiquettes";
import { creerPdf, tracer } from "./planche-pdf";

const CODE = "PL7K2M9QXA";

/** Dessine le code comme une photo : 4 points par module, avec une marge blanche. */
function photographier(code: string, type: string): ImageData {
  const { colonnes, rangees, traits } = tracer(code, type);
  const [grain, marge] = [4, 40];
  const haut = type === "barres" ? 80 : grain;
  const width = colonnes * grain + 2 * marge;
  const height = rangees * haut + 2 * marge;
  const data = new Uint8ClampedArray(width * height * 4).fill(255);
  for (const { x, y, largeur } of traits) {
    for (let ligne = 0; ligne < haut; ligne++) {
      const debut = ((marge + y * haut + ligne) * width + marge + x * grain) * 4;
      for (let point = 0; point < largeur * grain; point++) data.fill(0, debut + point * 4, debut + point * 4 + 3);
    }
  }
  return { data, width, height, colorSpace: "srgb" } as ImageData;
}

test.each([
  ["qr", "QRCode"],
  ["barres", "Code128"],
])("l'étiquette %s se relit avec le lecteur du site", async (type, format) => {
  const wasm = await readFile(createRequire(import.meta.url).resolve("zxing-wasm/reader/zxing_reader.wasm"));
  prepareZXingModule({ overrides: { wasmBinary: new Uint8Array(wasm).buffer } });

  const lus = await readBarcodes(photographier(CODE, type));

  expect(lus.map(({ text, format: lu }) => [text, lu])).toEqual([[CODE, format]]);
});

const pages = (pdf: ArrayBuffer) => Buffer.from(pdf).toString("latin1").match(/\/Type \/Page\b/g)?.length;

test.each(Object.entries(FORMATS))("remplit les feuilles du format %s sans en sortir", (cle, format) => {
  const parPage = format.colonnes * format.rangees;
  const etiquettes = Array.from({ length: parPage + 1 }, () => ({ code: CODE, modele: "Samsung Galaxy A15 128 Go Bleu nuit" }));

  expect(pages(creerPdf(etiquettes.slice(1), cle, "qr"))).toBe(1);
  expect(pages(creerPdf(etiquettes, cle, "barres"))).toBe(2);
  expect(2 * format.marge[0] + format.colonnes * (format.largeur + format.ecart) - format.ecart).toBeLessThanOrEqual(format.page[0]);
  expect(format.marge[1] + format.rangees * format.hauteur).toBeLessThanOrEqual(format.page[1]);
});

test("imprime une étiquette sans modèle", () => {
  expect(pages(creerPdf([{ code: CODE, modele: "" }], "a4-24", "qr"))).toBe(1);
});
