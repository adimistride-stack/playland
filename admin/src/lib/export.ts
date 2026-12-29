/** Les fichiers « Exporter » : du CSV que l'Excel français ouvre directement. */
export type Cellule = string | number | null | undefined;

const NOMBRE = new Intl.NumberFormat("fr-FR", { useGrouping: false, maximumFractionDigits: 6 });

function cellule(valeur: Cellule) {
  if (typeof valeur === "number") return NOMBRE.format(valeur);
  const texte = valeur ?? "";
  // Un texte saisi sur un téléphone ne doit pas devenir une formule.
  const sur = /^[=+\-@\t\r]/.test(texte) ? `'${texte}` : texte;
  return /[";\r\n]/.test(sur) ? `"${sur.replaceAll('"', '""')}"` : sur;
}

/** La marque d'ordre des octets fait lire l'UTF-8 à Excel ; le point-virgule fait les colonnes. */
export const csv = (lignes: Cellule[][]) =>
  `\uFEFF${lignes.map((ligne) => ligne.map(cellule).join(";")).join("\r\n")}\r\n`;

export const fichierCsv = (nom: string, lignes: Cellule[][]) =>
  new Response(csv(lignes), {
    headers: {
      "Content-Type": "text/csv; charset=utf-8",
      "Content-Disposition": `attachment; filename="${nom}.csv"`,
      "Cache-Control": "no-store",
    },
  });

/** « 29/12/2026 10:32 », à l'heure de l'administrateur. */
export const dateCsv = (date: string) =>
  new Intl.DateTimeFormat("fr-FR", { dateStyle: "short", timeStyle: "short", timeZone: "Europe/Paris" }).format(
    new Date(date),
  );
