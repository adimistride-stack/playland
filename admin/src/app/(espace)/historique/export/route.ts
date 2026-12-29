import { boutiqueChoisie } from "@/lib/boutique";
import { exigerAdministrateur } from "@/lib/compte";
import { dateCsv, fichierCsv } from "@/lib/export";
import { ETATS, lireFiltres, lireHistorique } from "@/lib/historique";
import { aujourdhui } from "@/lib/pilotage";

export async function GET(requete: Request) {
  const { client } = await exigerAdministrateur();
  const demande = new URL(requete.url).searchParams;
  const operations = await lireHistorique(
    client,
    await boutiqueChoisie(),
    lireFiltres((nom) => demande.get(nom) ?? ""),
  );
  return fichierCsv(`historique-${aujourdhui()}`, [
    ["Opération", "Détail", "Montant", "Devise", "Auteur", "Téléphone", "Serveur", "État"],
    ...operations.map((o) => [
      o.libelle,
      o.detail,
      o.montant,
      o.devise,
      o.auteur,
      dateCsv(o.faite_le),
      dateCsv(o.recue_le),
      ETATS[o.etat][0],
    ]),
  ]);
}
