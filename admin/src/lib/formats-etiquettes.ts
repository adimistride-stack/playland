type Format = {
  nom: string;
  page: [largeur: number, hauteur: number];
  colonnes: number;
  rangees: number;
  largeur: number;
  hauteur: number;
  marge: [gauche: number, haut: number];
  ecart: number;
};

/** Mesures en millimètres. */
export const FORMATS: Record<string, Format> = {
  "a4-24": {
    nom: "Feuille A4, 24 étiquettes de 70 x 37 mm",
    page: [210, 297],
    colonnes: 3,
    rangees: 8,
    largeur: 70,
    hauteur: 37,
    marge: [0, 0.5],
    ecart: 0,
  },
  "a4-65": {
    nom: "Feuille A4, 65 étiquettes de 38 x 21 mm",
    page: [210, 297],
    colonnes: 5,
    rangees: 13,
    largeur: 38.1,
    hauteur: 21.2,
    marge: [4.75, 10.7],
    ecart: 2.5,
  },
  "rouleau-50": {
    nom: "Rouleau, étiquettes de 50 x 30 mm",
    page: [50, 30],
    colonnes: 1,
    rangees: 1,
    largeur: 50,
    hauteur: 30,
    marge: [0, 0],
    ecart: 0,
  },
};

export const TYPES: Record<string, string> = { qr: "QR code", barres: "Code-barres" };
