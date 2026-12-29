import { SearchX } from "lucide-react";
import Link from "next/link";
import { buttonVariants } from "@/components/ui/button";
import { MessageErreur } from "./message-erreur";

export default function Introuvable() {
  return (
    <main className="flex min-h-dvh items-center p-6">
      <MessageErreur
        Icone={SearchX}
        titre="Page introuvable"
        texte="Cette page n'existe pas ou n'existe plus."
        
      >
        <Link href="/" className={`${buttonVariants()} h-10 md:h-9`}>
          Retour au tableau de bord
        </Link>
      </MessageErreur>
    </main>
  );
}
