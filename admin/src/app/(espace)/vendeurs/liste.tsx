"use client";

import { ChevronRight, Search } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { cn } from "cn";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { ecrireTelephone, type Vendeur } from "@/lib/vendeurs";
import { Badge, CADRE, EN_TETE_TABLE } from "../panneau";
import { Initiales } from "./initiales";

export function ComptesVendeurs({ vendeurs, choisi }: { vendeurs: Vendeur[]; choisi?: string }) {
  const [recherche, setRecherche] = useState<string | null>(null);
  const cherche = recherche?.trim().toLocaleLowerCase("fr") ?? "";
  const montres = vendeurs.filter((v) =>
    [v.nom, v.email, v.telephone, v.point_de_vente].join(" ").toLocaleLowerCase("fr").includes(cherche),
  );
  return (
    <section className={cn(CADRE, "overflow-hidden")}>
      <div className="flex flex-wrap items-center justify-between gap-3 p-5">
        <h2 className="text-base font-bold">Comptes vendeurs</h2>
        {recherche === null ? (
          <Button variant="outline" onClick={() => setRecherche("")} className="h-10 gap-2 px-3 md:h-9">
            <Search aria-hidden />
            Rechercher
          </Button>
        ) : (
          <Input
            autoFocus
            type="search"
            aria-label="Rechercher un vendeur"
            placeholder="Rechercher"
            value={recherche}
            onChange={(e) => setRecherche(e.target.value)}
            onBlur={() => !recherche && setRecherche(null)}
            className="h-10 w-full text-base sm:w-64 md:h-9 md:text-sm"
          />
        )}
      </div>
      {montres.length === 0 ? (
        <p className="px-5 pb-5 text-sm">Aucun vendeur.</p>
      ) : (
        <table className="w-full table-fixed text-sm">
          <thead className={EN_TETE_TABLE}>
            <tr>
              <th className="w-1/2 px-5 py-2.5 font-semibold">Vendeur</th>
              <th className="px-2 py-2.5 font-semibold max-sm:hidden">Point de vente</th>
              <th className="px-2 py-2.5 font-semibold">Statut</th>
              <th aria-label="Ouvrir" className="w-10" />
            </tr>
          </thead>
          <tbody className="divide-y">
            {montres.map((v) => (
              <tr key={v.id} className={cn("relative hover:bg-muted", v.id === choisi && "bg-muted/60")}>
                <td className="px-5 py-3">
                  <span className="flex items-center gap-3">
                    <Initiales nom={v.nom} />
                    <span className="grid min-w-0">
                      <Link
                        href={`?vendeur=${v.id}`}
                        scroll={false}
                        aria-current={v.id === choisi ? "true" : undefined}
                        className="truncate font-semibold after:absolute after:inset-0"
                      >
                        {v.nom}
                      </Link>
                      <span className="truncate text-muted-foreground">
                        {v.telephone ? ecrireTelephone(v.telephone) : v.email}
                      </span>
                    </span>
                  </span>
                </td>
                <td className="px-2 py-3 max-sm:hidden">{v.point_de_vente ?? "Sans point de vente"}</td>
                <td className="px-2 py-3">
                  <Badge teinte={v.actif ? "vert" : "rouge"}>{v.actif ? "Actif" : "Désactivé"}</Badge>
                </td>
                <td className="pr-3">
                  <ChevronRight aria-hidden className="size-4 text-muted-foreground" />
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </section>
  );
}
