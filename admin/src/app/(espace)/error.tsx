"use client";

import { Panne } from "../panne";

export default function Echec({ retry }: { error: unknown; retry: () => void }) {
  return <Panne retry={retry} className="mt-10" />;
}
