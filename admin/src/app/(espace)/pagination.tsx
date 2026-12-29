"use client";

import { ChevronLeft, ChevronRight } from "lucide-react";
import { Children, useState } from "react";
import { Button } from "@/components/ui/button";

/** Le corps d'un tableau, vingt lignes par page. Les boutons n'apparaissent qu'au-delà. */
export function CorpsPagine({ children, taille = 20, ...props }: React.ComponentProps<"tbody"> & { taille?: number }) {
  const lignes = Children.toArray(children);
  const [demandee, setPage] = useState(1);
  const pages = Math.max(1, Math.ceil(lignes.length / taille));
  // Une recherche peut raccourcir la liste sous la page regardée.
  const page = Math.min(demandee, pages);
  return (
    <>
      <tbody {...props}>{lignes.slice((page - 1) * taille, page * taille)}</tbody>
      {pages > 1 && (
        <caption className="caption-bottom border-t">
          <nav aria-label="Pages" className="flex items-center justify-between gap-3 px-4 py-2">
            <Button variant="outline" disabled={page === 1} onClick={() => setPage(page - 1)} className="h-10 gap-1 md:h-9">
              <ChevronLeft aria-hidden />
              Précédent
            </Button>
            <span className="text-muted-foreground">
              Page {page} sur {pages}
            </span>
            <Button variant="outline" disabled={page === pages} onClick={() => setPage(page + 1)} className="h-10 gap-1 md:h-9">
              Suivant
              <ChevronRight aria-hidden />
            </Button>
          </nav>
        </caption>
      )}
    </>
  );
}
