import { crc32 } from "node:zlib";

/** Une feuille par tableau : son nom, puis ses rangées, titres compris. */
export type Feuille = { nom: string; rangees: (string | number)[][] };

const echapper = (texte: string) =>
  texte.replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]!);

const XML = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
const NS = "http://schemas.openxmlformats.org";

function feuille({ rangees }: Feuille) {
  // Sans attribut r, Excel place les cellules dans l'ordre.
  const cellule = (v: string | number) =>
    typeof v === "number" ? `<c><v>${v}</v></c>` : `<c t="inlineStr"><is><t>${echapper(v)}</t></is></c>`;
  const lignes = rangees.map((r) => `<row>${r.map(cellule).join("")}</row>`).join("");
  return `${XML}<worksheet xmlns="${NS}/spreadsheetml/2006/main"><cols><col min="1" max="8" width="28" customWidth="1"/></cols><sheetData>${lignes}</sheetData></worksheet>`;
}

/** Une archive zip sans compression, ce qu'Excel accepte. */
function archiver(fichiers: [nom: string, contenu: string][]): Buffer {
  const corps: Buffer[] = [];
  const index: Buffer[] = [];
  let position = 0;
  for (const [nom, contenu] of fichiers) {
    const [titre, donnees] = [Buffer.from(nom), Buffer.from(contenu)];
    // Version 20, drapeau UTF-8, sans compression, somme et tailles.
    const commun = Buffer.alloc(26);
    commun.writeUInt16LE(20, 0);
    commun.writeUInt16LE(0x800, 2);
    commun.writeUInt32LE(crc32(donnees), 10);
    commun.writeUInt32LE(donnees.length, 14);
    commun.writeUInt32LE(donnees.length, 18);
    commun.writeUInt16LE(titre.length, 22);
    const local = Buffer.concat([Buffer.from("PK\x03\x04"), commun, titre, donnees]);
    const fin = Buffer.alloc(14);
    fin.writeUInt32LE(position, 10);
    index.push(Buffer.concat([Buffer.from("PK\x01\x02\x14\x00"), commun, fin, titre]));
    corps.push(local);
    position += local.length;
  }
  const table = Buffer.concat(index);
  const fin = Buffer.alloc(18);
  fin.writeUInt16LE(fichiers.length, 4);
  fin.writeUInt16LE(fichiers.length, 6);
  fin.writeUInt32LE(table.length, 8);
  fin.writeUInt32LE(position, 12);
  return Buffer.concat([...corps, table, Buffer.from("PK\x05\x06"), fin]);
}

export function classeur(feuilles: Feuille[]): Buffer {
  const rang = feuilles.map((_, i) => i + 1);
  const type = "application/vnd.openxmlformats-officedocument.spreadsheetml";
  const lien = `${NS}/officeDocument/2006/relationships`;
  return archiver([
    [
      "[Content_Types].xml",
      `${XML}<Types xmlns="${NS}/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="${type}.sheet.main+xml"/>${rang.map((i) => `<Override PartName="/xl/worksheets/sheet${i}.xml" ContentType="${type}.worksheet+xml"/>`).join("")}</Types>`,
    ],
    [
      "_rels/.rels",
      `${XML}<Relationships xmlns="${NS}/package/2006/relationships"><Relationship Id="rId1" Type="${lien}/officeDocument" Target="xl/workbook.xml"/></Relationships>`,
    ],
    [
      "xl/workbook.xml",
      `${XML}<workbook xmlns="${NS}/spreadsheetml/2006/main" xmlns:r="${lien}"><sheets>${feuilles.map(({ nom }, i) => `<sheet name="${echapper(nom.slice(0, 31))}" sheetId="${i + 1}" r:id="rId${i + 1}"/>`).join("")}</sheets></workbook>`,
    ],
    [
      "xl/_rels/workbook.xml.rels",
      `${XML}<Relationships xmlns="${NS}/package/2006/relationships">${rang.map((i) => `<Relationship Id="rId${i}" Type="${lien}/worksheet" Target="worksheets/sheet${i}.xml"/>`).join("")}</Relationships>`,
    ],
    ...feuilles.map((f, i): [string, string] => [`xl/worksheets/sheet${i + 1}.xml`, feuille(f)]),
  ]);
}
