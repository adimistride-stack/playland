import { boutiqueChoisie, reference } from "@/lib/boutique";
import { exigerAdministrateur } from "@/lib/compte";
import { fichierCsv } from "@/lib/export";
import { lirePeriode } from "@/lib/pilotage";
import { cartes, lireComptes, lireVersementsDe, MOYENS, statutDe } from "@/lib/versements";

export async function GET(requete: Request) {
  const { client } = await exigerAdministrateur();
  const demande = new URL(requete.url).searchParams;
  const lire = (nom: string) => demande.get(nom) ?? "";
  const { debut, fin } = lirePeriode(lire("periode") || "jour", lire("debut"), lire("fin"));
  const [boutique, tous] = await Promise.all([boutiqueChoisie(), lireComptes(client, debut, fin)]);
  const comptes = boutique ? tous.filter(({ point_id }) => point_id === boutique) : tous;
  const versements = await lireVersementsDe(
    client,
    comptes.map(({ vendeur }) => vendeur),
    { debut, fin },
  );
  return fichierCsv(`versements-${debut}-${fin}`, [
    ["Période", debut, fin],
    [],
    ["Vendeur", "Point de vente", "Devise", "Encaissements", "Remboursements", "Versements confirmés", "Solde dû"],
    ...comptes.map((c) => {
      const { encaissements, confirmes, du } = cartes(c);
      return [c.nom, c.point, c.devise, encaissements, c.rembourse, confirmes, du];
    }),
    [],
    ["Référence", "Date", "Vendeur", "Moyen", "Montant", "Devise", "Statut", "Motif du refus"],
    ...versements.map((v) => [
      reference("VR", v.numero),
      v.date_versement.split("-").reverse().join("/"),
      v.vendeur.nom,
      MOYENS[v.moyen],
      v.montant,
      v.devise,
      statutDe(v)[0],
      v.motif_refus,
    ]),
  ]);
}
