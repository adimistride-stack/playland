import { cn } from "cn";
import type { Groupe, Totaux } from "@/lib/pilotage";
import { Panneau } from "../panneau";

// Paire vérifiée pour les daltoniens, en clair comme en sombre.
const COULEUR_CA = "bg-[#2a78d6] dark:bg-[#3987e5]";
const COULEUR_BENEFICE = "bg-[#eb6834] dark:bg-[#d95926]";

type Ecrire = (montant: number) => string;

function Legende({ couleur, children }: { couleur: string; children: React.ReactNode }) {
  return (
    <span className="flex items-center gap-1.5">
      <span className={cn("size-3 rounded-sm", couleur)} aria-hidden />
      {children}
    </span>
  );
}

export function Evolution({ points, ecrire }: { points: (Totaux & { cle: string; libelle: string })[]; ecrire: Ecrire }) {
  const sommet = Math.max(0, ...points.flatMap(({ ca, benefice }) => [ca, Math.abs(benefice)]));
  const hauteur = (valeur: number) => ({ height: sommet ? `${(Math.abs(valeur) / sommet) * 100}%` : 0 });
  return (
    <Panneau titre="Évolution" className="mt-4">
      <div className="flex flex-wrap gap-x-4 gap-y-1 text-sm">
        <Legende couleur={COULEUR_CA}>Chiffre d&apos;affaires</Legende>
        <Legende couleur={COULEUR_BENEFICE}>Bénéfice</Legende>
        <Legende couleur="bg-destructive">Perte</Legende>
        <span className="ml-auto text-muted-foreground">Sommet : {ecrire(sommet)}</span>
      </div>
      <div className="mt-2 overflow-x-auto">
        <ul className="flex h-48 items-end gap-1 border-b">
          {points.map(({ cle, libelle, ca, benefice }) => (
            <li
              key={cle}
              title={`${libelle} : ${ecrire(ca)}, bénéfice ${ecrire(benefice)}`}
              className="flex h-full min-w-2 max-w-16 flex-1 items-end gap-0.5 hover:bg-muted"
            >
              <span className={cn("flex-1 rounded-t-sm", COULEUR_CA)} style={hauteur(ca)} />
              <span
                className={cn("flex-1 rounded-t-sm", benefice < 0 ? "bg-destructive" : COULEUR_BENEFICE)}
                style={hauteur(benefice)}
              />
            </li>
          ))}
        </ul>
      </div>
      <p className="mt-1 flex justify-between text-sm text-muted-foreground">
        <span>{points[0]?.libelle}</span>
        {points.length > 1 && <span>{points.at(-1)?.libelle}</span>}
      </p>
      <details className="mt-2 text-sm">
        <summary className="cursor-pointer py-1">Voir les chiffres</summary>
        <ul className="grid grid-cols-[repeat(auto-fill,minmax(min(100%,16rem),1fr))] gap-x-6">
          {points
            .filter(({ quantite }) => quantite > 0)
            .map(({ cle, libelle, ca, benefice }) => (
              <li key={cle} className="border-b py-1">
                <span className="font-semibold">{libelle}</span> : {ecrire(ca)}, bénéfice {ecrire(benefice)}
              </li>
            ))}
        </ul>
      </details>
    </Panneau>
  );
}

const MONTRES = 10;

/** Les dix premiers, la barre suivant la valeur qui les classe. */
export function Classement({
  titre,
  groupes,
  par,
  ecrire,
}: {
  titre: string;
  groupes: Groupe[];
  par: "quantite" | "ca" | "benefice";
  ecrire: Ecrire;
}) {
  const classes = [...groupes].sort((a, b) => b[par] - a[par] || a.nom.localeCompare(b.nom));
  const sommet = Math.max(0, ...classes.map((groupe) => groupe[par]));
  return (
    <Panneau titre={titre}>
      {classes.length === 0 ? (
        <p className="text-muted-foreground">Aucune vente sur cette période.</p>
      ) : (
        <ol className="grid gap-3">
          {classes.slice(0, MONTRES).map((groupe) => (
            <li key={groupe.id}>
              <p className="flex flex-wrap items-baseline justify-between gap-x-3">
                <span className="min-w-0 font-semibold break-words">{groupe.nom}</span>
                <span className="text-sm">
                  {groupe.quantite} vendu{groupe.quantite > 1 && "s"}, {ecrire(groupe.ca)}, bénéfice{" "}
                  <span className={groupe.benefice < 0 ? "text-destructive" : undefined}>{ecrire(groupe.benefice)}</span>
                </span>
              </p>
              <span
                className={cn("mt-1 block h-1.5 rounded-r-sm", par === "benefice" ? COULEUR_BENEFICE : COULEUR_CA)}
                style={{ width: sommet ? `${(Math.max(0, groupe[par]) / sommet) * 100}%` : 0 }}
                aria-hidden
              />
            </li>
          ))}
        </ol>
      )}
      {classes.length > MONTRES && (
        <p className="mt-3 text-sm text-muted-foreground">
          Les {MONTRES} premiers sur {classes.length}.
        </p>
      )}
    </Panneau>
  );
}
