import Link from "next/link";
import type { stockFaible } from "@/lib/stock";
import { Cartes, CASE, Panneau } from "../panneau";

export function StockFaible({ alertes }: { alertes: ReturnType<typeof stockFaible> }) {
  if (alertes.length === 0) return null;
  return (
    <Panneau titre="Stock faible" className="mt-4 border-destructive">
      <Cartes>
        {alertes.map(({ modele, nom, point, boutique, disponible, seuil }) => (
          <li key={`${modele}-${point}`}>
            <Link href={`/catalogue/${modele}`} className={CASE}>
              <span className="block font-semibold break-words">{nom}</span>
              <span className="block text-sm break-words">
                {boutique} : {disponible} en stock, alerte en dessous de {seuil}
              </span>
            </Link>
          </li>
        ))}
      </Cartes>
    </Panneau>
  );
}
