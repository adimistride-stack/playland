import bwipjs from "bwip-js/node";
import { jsPDF } from "jspdf";
import { FORMATS } from "./formats-etiquettes";

/** `modele` est vide pour une étiquette préparée à l'avance. */
export type Etiquette = { code: string; modele: string };
type Zone = { x: number; y: number; largeur: number; hauteur: number };

/** Les traits noirs du code, en modules. Le QR code est carré, le code-barres n'a qu'une rangée. */
export function tracer(code: string, type: string) {
  const [symbole] = bwipjs.raw({ bcid: type === "barres" ? "code128" : "qrcode", text: code });
  const traits: { x: number; y: number; largeur: number }[] = [];
  if ("sbs" in symbole) {
    let x = 0;
    symbole.sbs.forEach((largeur, rang) => {
      if (rang % 2 === 0) traits.push({ x, y: 0, largeur });
      x += largeur;
    });
    return { colonnes: x, rangees: 1, traits };
  }
  const { pixs, pixx, pixy } = symbole;
  for (let y = 0; y < pixy; y++) {
    for (let x = 0; x < pixx; x++) {
      if (!pixs[y * pixx + x]) continue;
      const debut = x;
      while (x < pixx && pixs[y * pixx + x]) x++;
      traits.push({ x: debut, y, largeur: x - debut });
    }
  }
  return { colonnes: pixx, rangees: pixy, traits };
}

/** Une étiquette par case. Elle ne porte que le modèle et le code : ni prix, ni coût. */
export function creerPdf(etiquettes: Etiquette[], format: string, type: string): ArrayBuffer {
  const { page, colonnes, rangees, largeur, hauteur, marge, ecart } = FORMATS[format];
  const orientation = page[0] > page[1] ? "landscape" : "portrait";
  const pdf = new jsPDF({ unit: "mm", format: page, orientation, compress: true });
  pdf.setProperties({ title: "Étiquettes Playland" });
  etiquettes.forEach((etiquette, rang) => {
    const place = rang % (colonnes * rangees);
    if (rang > 0 && place === 0) pdf.addPage(page, orientation);
    const bord = Math.min(3, hauteur * 0.09);
    const zone = {
      x: marge[0] + (place % colonnes) * (largeur + ecart) + bord,
      y: marge[1] + Math.floor(place / colonnes) * hauteur + bord,
      largeur: largeur - 2 * bord,
      hauteur: hauteur - 2 * bord,
    };
    if (type === "barres") poserBarres(pdf, etiquette, zone);
    else poserQr(pdf, etiquette, zone);
  });
  return pdf.output("arraybuffer");
}

/** Le code écrit sous le QR code, à sa largeur, et le modèle à droite. */
function poserQr(pdf: jsPDF, { code, modele }: Etiquette, zone: Zone) {
  // Sous le carré : la marge blanche qu'un lecteur attend, puis la hauteur du texte.
  const cote = Math.min(zone.hauteur / 1.29, zone.largeur * 0.48);
  const x = modele ? zone.x : zone.x + (zone.largeur - cote) / 2;
  const y = zone.y + (zone.hauteur - cote * 1.29) / 2;
  poserCode(pdf, code, "qr", { x, y, largeur: cote, hauteur: cote });
  ecrireCode(pdf, code, x, y + cote * 1.29, cote);
  ecrire(pdf, modele, { ...zone, x: x + cote + 3, y, largeur: zone.largeur - cote - 3 }, 4);
}

function poserBarres(pdf: jsPDF, { code, modele }: Etiquette, zone: Zone) {
  const texte = Math.min(8, zone.hauteur * 0.32);
  ecrire(pdf, modele, { ...zone, hauteur: texte }, 2);
  poserCode(pdf, code, "barres", { ...zone, y: zone.y + texte, hauteur: zone.hauteur - texte - 4.5 });
  ecrireCode(pdf, code, zone.x, zone.y + zone.hauteur - 0.8, zone.largeur);
}

function poserCode(pdf: jsPDF, code: string, type: string, zone: Zone) {
  const { colonnes, rangees, traits } = tracer(code, type);
  const trait = zone.largeur / colonnes;
  const pas = zone.hauteur / rangees;
  // Les rangées se recouvrent d'un rien : sans cela, un filet blanc apparaît entre elles.
  const recouvrement = rangees > 1 ? 0.05 : 0;
  for (const { x, y, largeur } of traits) {
    pdf.rect(zone.x + x * trait, zone.y + y * pas, largeur * trait, pas + recouvrement, "F");
  }
}

function ecrire(pdf: jsPDF, texte: string, zone: Zone, lignesMax: number) {
  if (!texte) return;
  pdf.setFont("helvetica", "bold");
  const taille = zone.largeur > 28 && zone.hauteur > 7 ? 9 : 6.5;
  pdf.setFontSize(taille);
  const interligne = taille * 0.42;
  const place = Math.max(1, Math.min(lignesMax, Math.floor(zone.hauteur / interligne)));
  const lignes: string[] = pdf.splitTextToSize(texte, zone.largeur);
  const gardees = lignes.slice(0, place);
  if (lignes.length > place) gardees[place - 1] = `${gardees[place - 1].slice(0, -3)}...`;
  gardees.forEach((ligne, rang) => pdf.text(ligne, zone.x, zone.y + taille * 0.32 + rang * interligne));
}

function ecrireCode(pdf: jsPDF, code: string, x: number, y: number, largeur: number) {
  pdf.setFont("courier", "bold");
  pdf.setFontSize(11);
  pdf.setFontSize(Math.min(11, (11 * largeur) / pdf.getTextWidth(code)));
  pdf.text(code, x, y);
}
