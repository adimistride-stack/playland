import { jsPDF } from "jspdf";
import type { NextRequest } from "next/server";
import { exigerAdministrateur } from "@/lib/compte";
import { classeur, type Feuille } from "@/lib/pilotage-export";
import { lireDemande, lireRapport, tableaux } from "@/lib/pilotage-rapport";

/** Une feuille après l'autre, en colonnes, sur des pages A4. */
function pdf(feuilles: Feuille[], titre: string): ArrayBuffer {
  const doc = new jsPDF({ unit: "mm", format: "a4", compress: true });
  doc.setProperties({ title: titre });
  let y = 16;
  const avancer = (pas: number) => {
    y += pas;
    if (y > 282) {
      doc.addPage();
      y = 16;
    }
  };
  // La police standard ne connaît pas l'espace fine des nombres français.
  const ecrire = (v: string | number) =>
    (typeof v === "number" ? v.toLocaleString("fr-FR") : v).replace(/\s/g, " ");
  doc.setFont("helvetica", "bold").setFontSize(16).text(titre, 14, y);
  avancer(10);
  for (const { nom, rangees } of feuilles) {
    doc.setFont("helvetica", "bold").setFontSize(12).text(nom, 14, y);
    avancer(7);
    // La première colonne prend la moitié de la page.
    const colonnes = Math.max(...rangees.map((r) => r.length));
    const pas = 92 / Math.max(1, colonnes - 1);
    rangees.forEach((rangee, rang) => {
      doc.setFont("helvetica", rang === 0 && nom !== "Synthèse" ? "bold" : "normal").setFontSize(9);
      rangee.forEach((v, i) => {
        const x = i === 0 ? 14 : 104 + (i - 1) * pas;
        doc.text(doc.splitTextToSize(ecrire(v), i === 0 ? 88 : pas - 2)[0] ?? "", x, y);
      });
      avancer(5);
    });
    avancer(5);
  }
  return doc.output("arraybuffer");
}

export async function GET(requete: NextRequest) {
  const { client } = await exigerAdministrateur();
  const parametres = requete.nextUrl.searchParams;
  const rapport = await lireRapport(client, lireDemande((nom) => parametres.get(nom)));
  const feuilles = tableaux(rapport);
  const excel = parametres.get("format") === "excel";
  const nom = `rapport-${rapport.debut}-${rapport.fin}.${excel ? "xlsx" : "pdf"}`;
  const corps = excel
    ? new Uint8Array(classeur(feuilles))
    : pdf(feuilles, `Rapport Playland du ${rapport.debut} au ${rapport.fin}`);
  return new Response(corps, {
    headers: {
      "Content-Type": excel ? "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" : "application/pdf",
      "Content-Disposition": `attachment; filename="${nom}"`,
    },
  });
}
