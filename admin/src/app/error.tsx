"use client";

import { Panne } from "./panne";

export default function Echec({ retry }: { error: unknown; retry: () => void }) {
  return (
    <main className="flex min-h-dvh items-center p-6">
      <Panne retry={retry} />
    </main>
  );
}
