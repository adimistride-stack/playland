"use client";

import { Button } from "@/components/ui/button";

export default function Echec({ retry }: { error: unknown; retry: () => void }) {
  return (
    <main role="alert" className="mx-auto flex min-h-dvh max-w-sm flex-col justify-center gap-4 p-6">
      <p>Le serveur ne répond pas. Vérifiez la connexion Internet, puis réessayez.</p>
      <Button onClick={() => retry()} className="h-12 text-base">
        Réessayer
      </Button>
    </main>
  );
}
