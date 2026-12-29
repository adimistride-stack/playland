import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

export type Choix = { code: string; nom: string };

export function Liste({
  nom,
  id = nom,
  libelle,
  choix,
  valeur,
  vide,
}: {
  nom: string;
  /** À donner quand le même nom revient plusieurs fois dans la page. */
  id?: string;
  libelle: string;
  choix: Choix[];
  valeur?: string;
  /** Libellé du choix vide ; sans lui, un choix est obligatoire. */
  vide?: string;
}) {
  return (
    <div className="grid min-w-0 gap-1.5">
      <Label htmlFor={id}>{libelle}</Label>
      <select
        id={id}
        name={nom}
        // React vide le formulaire après l'envoi : la clé réapplique le choix rendu par le serveur.
        key={valeur}
        defaultValue={valeur ?? ""}
        required={!vide}
        className="h-10 md:h-9 w-full rounded-lg border border-input bg-card px-2.5 text-base md:text-sm outline-none focus-visible:border-ring focus-visible:ring-3 focus-visible:ring-ring/50"
      >
        <option value="" disabled={!vide}>
          {vide ?? "Choisir"}
        </option>
        {choix.map(({ code, nom: texte }) => (
          <option key={code} value={code}>
            {texte}
          </option>
        ))}
      </select>
    </div>
  );
}

export function Texte({
  nom,
  id = nom,
  libelle,
  valeur,
  ...options
}: { nom: string; libelle: string; valeur?: string } & Omit<React.ComponentProps<"input">, "name">) {
  return (
    <div className="grid min-w-0 gap-1.5">
      <Label htmlFor={id}>{libelle}</Label>
      <Input
        id={id}
        name={nom}
        defaultValue={valeur}
        maxLength={80}
        required
        className="h-10 md:h-9 text-base md:text-sm"
        {...options}
      />
    </div>
  );
}
