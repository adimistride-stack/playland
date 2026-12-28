import type { NextRequest } from "next/server";
import { exigerAdministrateur } from "@/lib/compte";
import {
  etiquetteDuCode,
  etiquettesDAccessoire,
  etiquettesDeLaPlanche,
  etiquettesDeLEnvoi,
  LIBRES_MAX,
  lireNombreEtiquettes,
} from "@/lib/etiquettes";
import { FORMATS, TYPES } from "@/lib/formats-etiquettes";
import { creerPdf } from "@/lib/planche-pdf";

const IDENTIFIANT = /^[0-9a-f-]{36}$/i;
const refuser = (message: string, status: number) =>
  new Response(message, { status, headers: { "Content-Type": "text/plain; charset=utf-8" } });

export async function GET(requete: NextRequest) {
  const { client } = await exigerAdministrateur();
  const champs = requete.nextUrl.searchParams;
  const format = champs.get("format") ?? "";
  const type = champs.get("type") ?? "";
  if (!Object.hasOwn(FORMATS, format) || !Object.hasOwn(TYPES, type)) {
    return refuser("Choisissez le papier et le code à imprimer.", 400);
  }
  const identifiant = (nom: string) => {
    const valeur = champs.get(nom);
    return valeur && IDENTIFIANT.test(valeur) ? valeur : null;
  };
  const [envoi, planche, modele, code] = [identifiant("envoi"), identifiant("planche"), identifiant("modele"), champs.get("code")];
  const nombre = lireNombreEtiquettes(champs.get("nombre"));
  if (modele && !nombre) return refuser(`Donnez un nombre de 1 à ${LIBRES_MAX}.`, 400);

  const etiquettes = envoi
    ? await etiquettesDeLEnvoi(client, envoi, champs.has("accessoires"))
    : planche
      ? await etiquettesDeLaPlanche(client, planche)
      : modele && nombre
        ? await etiquettesDAccessoire(client, modele, nombre)
        : code
          ? await etiquetteDuCode(client, code)
          : [];
  if (etiquettes.length === 0) return refuser("Aucune étiquette ne correspond. Vérifiez le code ou l'envoi.", 404);
  return new Response(creerPdf(etiquettes, format, type), {
    headers: {
      "Content-Type": "application/pdf",
      "Content-Disposition": 'inline; filename="etiquettes.pdf"',
      "Cache-Control": "private, no-store",
    },
  });
}
