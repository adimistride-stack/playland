import { TooltipProvider } from "@/components/ui/tooltip";
import { boutiqueChoisie, COOKIE_BOUTIQUE } from "@/lib/boutique";
import { exigerAdministrateur } from "@/lib/compte";
import { lireTaches } from "@/lib/pilotage-accueil";
import { aujourdhui } from "@/lib/pilotage";
import { lirePointsDeVente } from "@/lib/points-de-vente";
import { Cadre } from "./entete";

export default async function Espace({ children }: LayoutProps<"/">) {
  const { client, compte } = await exigerAdministrateur();
  const [points, choisie] = await Promise.all([lirePointsDeVente(client), boutiqueChoisie()]);
  const boutique = points.find(({ id }) => id === choisie) ?? null;
  const taches = await lireTaches(client, boutique, aujourdhui());
  return (
    <TooltipProvider>
      <Cadre
        nom={compte.nom}
        points={points.map(({ id, nom }) => ({ id, nom }))}
        boutique={boutique?.id ?? ""}
        cookie={COOKIE_BOUTIQUE}
        taches={taches}
      >
        {children}
      </Cadre>
    </TooltipProvider>
  );
}
