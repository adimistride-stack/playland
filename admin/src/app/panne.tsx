"use client";

import { CloudAlert, House, RotateCcw } from "lucide-react";
import Link from "next/link";
import { Button, buttonVariants } from "@/components/ui/button";
import { MessageErreur } from "./message-erreur";

export function Panne({ retry, className }: { retry: () => void; className?: string }) {
  return (
    <MessageErreur
      Icone={CloudAlert}
      titre="Cette page n'a pas pu s'afficher"
      texte="Vos données sont en sécurité. Vérifiez la connexion, puis réessayez."
      className={className}
    >
      <Button onClick={() => retry()} className="h-10 gap-2 md:h-9">
        <RotateCcw aria-hidden />
        Réessayer
      </Button>
      <Link href="/" className={`${buttonVariants({ variant: "outline" })} h-10 gap-2 md:h-9`}>
        <House aria-hidden />
        Accueil
      </Link>
    </MessageErreur>
  );
}
