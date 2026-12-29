import { etatDe, lireMontant } from "./ajout";

export type Telephone = {
  cle: number;
  imei: string;
  batterie: string;
  ecran: string;
  coque: string;
  etat: string;
  remarque: string;
  achat: string;
  vente: string;
};

export const telephoneVide = (cle: number, achat = "", vente = ""): Telephone => ({
  cle,
  imei: "",
  batterie: "",
  ecran: "",
  coque: "",
  etat: "",
  remarque: "",
  achat,
  vente,
});

export const FRAIS_SAISIS = [
  { nature: "transport", nom: "Transport" },
  { nature: "douane", nom: "Douane" },
  { nature: "autres", nom: "Autres frais" },
] as const;

/** Les devises de la saisie : celle des prix d'achat et des frais, celle des prix de vente. */
export type Devises = { achat: string; vente: string };

export const versTelephone = (t: Telephone, devises: Devises) => ({
  imei: t.imei.trim() || null,
  batterie: t.batterie.trim() ? Number(t.batterie) : null,
  etat: etatDe(t.ecran, t.coque, t.etat),
  remarque: t.remarque.trim() || null,
  prix_achat: lireMontant(t.achat),
  prix_vente: lireMontant(t.vente),
  devise: devises.achat,
  devise_vente: devises.vente,
});

/**
 * Le bénéfice d'une pièce, dans la devise d'achat : prix de vente moins prix d'achat et part des
 * frais, partagés selon la valeur d'achat. Null s'il manque un prix ou un taux. `taux` : ce que vaut
 * 1 euro.
 */
export function benefice(
  { achat, vente }: { achat: number | null; vente: number | null },
  { frais, valeur }: { frais: number; valeur: number },
  devises: Devises,
  taux: Record<string, number>,
) {
  const de = devises.vente === "EUR" ? 1 : taux[devises.vente];
  const vers = devises.achat === "EUR" ? 1 : taux[devises.achat];
  if (!achat || !vente || !de || !vers) return null;
  const revient = achat + (valeur ? (frais * achat) / valeur : 0);
  const gain = (vente / de) * vers - revient;
  return { gain, revient, pourcent: Math.round((gain / revient) * 100) };
}
