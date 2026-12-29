"use client";

import { AlertDialog } from "@base-ui/react/alert-dialog";
import { cn } from "cn";
import { Button } from "@/components/ui/button";

export function Confirmer({
  bouton,
  titre,
  explication,
  desactive,
  principal = false,
  className,
  icone,
  reduit = false,
  onConfirmer,
}: {
  bouton: string;
  titre: string;
  explication: string;
  desactive: boolean;
  /** L'action principale de la page, et non une action parmi d'autres. */
  principal?: boolean;
  className?: string;
  icone?: React.ReactNode;
  /** Dans une liste : l'icône seule, le libellé restant lu par les lecteurs d'écran. */
  reduit?: boolean;
  onConfirmer: () => void;
}) {
  return (
    <AlertDialog.Root>
      <AlertDialog.Trigger
        render={
          <Button
            variant={principal ? "default" : "outline"}
            disabled={desactive}
            aria-label={reduit ? titre : undefined}
            className={cn(principal ? "h-10 md:h-9 px-4" : "h-10 md:h-9 flex-auto px-3 md:flex-none", className)}
          />
        }
      >
        {icone}
        {!reduit && bouton}
      </AlertDialog.Trigger>
      <AlertDialog.Portal>
        <AlertDialog.Backdrop className="fixed inset-0 z-50 bg-black/50" />
        <AlertDialog.Popup className="fixed top-1/2 left-1/2 z-50 grid w-[calc(100%-2rem)] max-w-md -translate-1/2 gap-3 rounded-lg border bg-card p-6">
          <AlertDialog.Title className="text-lg font-semibold break-words">{titre}</AlertDialog.Title>
          <AlertDialog.Description>{explication}</AlertDialog.Description>
          <div className="mt-2 flex flex-wrap justify-end gap-3">
            <AlertDialog.Close render={<Button variant="outline" className="h-10 md:h-9 px-4" />}>Annuler</AlertDialog.Close>
            <AlertDialog.Close render={<Button className="h-10 md:h-9 px-4" />} onClick={onConfirmer}>
              {bouton}
            </AlertDialog.Close>
          </div>
        </AlertDialog.Popup>
      </AlertDialog.Portal>
    </AlertDialog.Root>
  );
}
