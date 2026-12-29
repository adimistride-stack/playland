import { reference } from "@/lib/boutique";
import { exigerAdministrateur } from "@/lib/compte";
import { dateCsv, fichierCsv } from "@/lib/export";
import { etatDe, lireVente, PAIEMENTS } from "@/lib/ventes";

export async function GET(_: Request, { params }: RouteContext<"/ventes/[id]/export">) {
  const { client } = await exigerAdministrateur();
  const vente = await lireVente(client, (await params).id);
  if (!vente) return new Response(null, { status: 404 });
  const { numero, devise, vendue_le, point, vendeur, paiement, lignes } = vente;
  return fichierCsv(reference("V", numero), [
    ["Vente", reference("V", numero), point.nom, vendeur.nom, dateCsv(vendue_le)],
    ["Paiement", paiement ? PAIEMENTS[paiement] : "Non renseigné"],
    ["État", etatDe(vente)[0]],
    [],
    [
      "Article",
      "Code",
      "Quantité",
      `Prix affiché (${devise})`,
      `Prix payé (${devise})`,
      "Coût avec frais",
      "Bénéfice",
      "Devise du coût",
      "Retourné",
    ],
    ...lignes.map((l) => [
      l.modele.nom,
      l.unite?.code,
      l.quantite,
      (l.prix_affiche ?? l.prix) * l.quantite,
      l.prix * l.quantite,
      l.cout && Math.round(l.cout.cout * 100) / 100,
      l.cout && Math.round(l.cout.benefice * 100) / 100,
      l.cout?.devise,
      l.retour ? "Oui" : "",
    ]),
  ]);
}
