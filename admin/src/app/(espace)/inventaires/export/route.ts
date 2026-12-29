import { reference } from "@/lib/boutique";
import { DECISIONS, lireInventaires } from "@/lib/cas";
import { exigerAdministrateur } from "@/lib/compte";
import { dateCsv, fichierCsv } from "@/lib/export";

export async function GET(requete: Request) {
  const { client } = await exigerAdministrateur();
  const id = new URL(requete.url).searchParams.get("id");
  const inventaire = (await lireInventaires(client)).find((i) => i.id === id);
  if (!inventaire) return new Response(null, { status: 404 });
  const { numero, point, vendeur, le, attendus, comptes, modeles, lignes, devise } = inventaire;
  return fichierCsv(reference("INV", numero), [
    ["Inventaire", reference("INV", numero), point, vendeur, dateCsv(le)],
    ["Stock attendu", attendus],
    ["Stock compté", comptes],
    ["Écart", comptes - attendus],
    [],
    ["Modèle", "Description", "Attendu", "Compté", "Écart"],
    ...modeles.map((m) => [m.nom, m.description, m.attendu, m.compte, m.compte - m.attendu]),
    [],
    ["Article en écart", "Code", "Attendu", "Compté", `Coût de l'écart (${devise})`, "Décision", "Commentaire"],
    ...lignes.map((l) => [
      l.nom ?? "Code inconnu",
      l.code,
      l.attendu,
      l.compte,
      l.cout,
      l.decision && DECISIONS[l.decision],
      l.commentaire,
    ]),
  ]);
}
