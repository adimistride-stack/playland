import { Button } from "@/components/ui/button";
import { FORMATS, TYPES } from "@/lib/formats-etiquettes";
import { Liste, type Choix } from "../champs";

const choix = (noms: [code: string, nom: string][]): Choix[] => noms.map(([code, nom]) => ({ code, nom }));
const CHOIX_FORMATS = choix(Object.entries(FORMATS).map(([code, { nom }]) => [code, nom]));
const CHOIX_TYPES = choix(Object.entries(TYPES));

/** Ouvre le PDF des étiquettes dans un nouvel onglet, prêt à imprimer. */
export function Impression({
  id = "impression",
  cachees = {},
  children,
}: {
  /** À donner quand la page contient plusieurs impressions. */
  id?: string;
  cachees?: Record<string, string>;
  children?: React.ReactNode;
}) {
  return (
    <form
      action="/etiquettes/pdf"
      target="_blank"
      className="grid items-end gap-4 @3xl:grid-cols-[minmax(0,2fr)_minmax(0,1fr)_auto]"
    >
      {Object.entries(cachees).map(([nom, valeur]) => (
        <input key={nom} type="hidden" name={nom} value={valeur} />
      ))}
      {children}
      <Liste nom="format" id={`${id}-format`} libelle="Papier" choix={CHOIX_FORMATS} valeur="a4-24" />
      <Liste nom="type" id={`${id}-type`} libelle="Code imprimé" choix={CHOIX_TYPES} valeur="qr" />
      <Button type="submit" variant="outline" className="h-10 md:h-9 px-4 md:justify-self-start">
        Ouvrir le PDF
      </Button>
    </form>
  );
}
