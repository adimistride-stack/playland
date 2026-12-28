import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

export type Choix = { code: string; nom: string };

export function Liste({
  nom,
  libelle,
  choix,
  valeur,
}: {
  nom: string;
  libelle: string;
  choix: Choix[];
  valeur?: string;
}) {
  return (
    <div className="grid gap-2">
      <Label htmlFor={nom}>{libelle}</Label>
      <select
        id={nom}
        name={nom}
        // React vide le formulaire après l'envoi : la clé réapplique le choix rendu par le serveur.
        key={valeur}
        defaultValue={valeur ?? ""}
        required
        className="h-12 w-full rounded-lg border border-input bg-background px-2.5 text-base outline-none focus-visible:border-ring focus-visible:ring-3 focus-visible:ring-ring/50"
      >
        <option value="" disabled>
          Choisir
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
  libelle,
  valeur,
  ...options
}: { nom: string; libelle: string; valeur?: string } & Omit<React.ComponentProps<"input">, "id" | "name">) {
  return (
    <div className="grid gap-2">
      <Label htmlFor={nom}>{libelle}</Label>
      <Input
        id={nom}
        name={nom}
        defaultValue={valeur}
        maxLength={80}
        required
        className="h-12 text-base md:text-base"
        {...options}
      />
    </div>
  );
}
