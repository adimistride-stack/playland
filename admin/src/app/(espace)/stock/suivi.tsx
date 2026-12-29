"use client";

import { ArrowRightLeft, Barcode, EllipsisVertical, Printer, QrCode, ScanBarcode } from "lucide-react";
import Link from "next/link";
import { startTransition, useActionState, useRef, useState } from "react";
import { buttonVariants } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "cn";
import { Lecteur } from "../envois/[id]/lecteur";
import { enregistrerImeis } from "./actions";

export type Trace = { colonnes: number; rangees: number; traits: { x: number; y: number; largeur: number }[] };

function Dessin({ trace, className }: { trace: Trace; className: string }) {
  return (
    <svg
      viewBox={`0 0 ${trace.colonnes} ${trace.rangees}`}
      preserveAspectRatio="none"
      shapeRendering="crispEdges"
      aria-hidden
      className={className}
    >
      {trace.traits.map(({ x, y, largeur }) => (
        <rect key={`${x}-${y}`} x={x} y={y} width={largeur} height={1} fill="#111111" />
      ))}
    </svg>
  );
}

const pdf = (code: string, type: string) => `/etiquettes/pdf?${new URLSearchParams({ code, type, format: "rouleau-50" })}`;

/** L'aperçu de l'étiquette, en code-barres ou en QR code, et son PDF. */
export function Etiquette({ code, barres, qr }: { code: string; barres: Trace; qr: Trace }) {
  const [type, setType] = useState("barres");
  return (
    <>
      <div className="grid gap-3 rounded-lg border p-4 sm:grid-cols-[minmax(0,1fr)_auto] sm:items-center">
        <figure className="justify-self-start rounded-md border border-dashed border-input bg-white p-3 text-center text-[#111111]">
          {type === "barres" ? <Dessin trace={barres} className="h-10 w-36" /> : <Dessin trace={qr} className="mx-auto size-24" />}
          <figcaption className="mt-1 text-xs font-bold tracking-widest">{code}</figcaption>
        </figure>
        <div className="grid justify-items-center gap-2">
          {[
            { valeur: "barres", nom: "Code-barres", Icone: Barcode },
            { valeur: "qr", nom: "QR code", Icone: QrCode },
          ].map(({ valeur, nom, Icone }) => (
            <button
              key={valeur}
              type="button"
              onClick={() => setType(valeur)}
              aria-pressed={type === valeur}
              className={cn(buttonVariants({ variant: "outline" }), "h-9 w-full px-3")}
            >
              <Icone aria-hidden />
              {nom}
            </button>
          ))}
          <a
            href={pdf(code, type)}
            target="_blank"
            className="py-1 text-sm font-semibold text-accent-foreground underline-offset-4 hover:underline"
          >
            Imprimer en PDF
          </a>
        </div>
      </div>
    </>
  );
}

export function Imeis({ code, imeis }: { code: string; imeis: string[] }) {
  const [message, enregistrer] = useActionState(enregistrerImeis.bind(null, code), null);
  const [camera, setCamera] = useState<number>();
  const formulaire = useRef<HTMLFormElement>(null);
  const envoyer = () => {
    if (!formulaire.current) return;
    const saisie = new FormData(formulaire.current);
    if (saisie.getAll("imei").filter(Boolean).join() !== imeis.join()) startTransition(() => enregistrer(saisie));
  };
  return (
    <form
      ref={formulaire}
      onSubmit={(evenement) => {
        evenement.preventDefault();
        envoyer();
      }}
      onBlur={envoyer}
      className="grid grid-cols-2 gap-3"
    >
      {[0, 1].map((rang) => (
        <div key={rang} className="grid min-w-0 gap-1.5">
          <Label htmlFor={`imei-${rang}`}>IMEI {rang + 1} · facultatif</Label>
          <div className="relative">
            <Input
              id={`imei-${rang}`}
              key={imeis[rang] ?? ""}
              name="imei"
              defaultValue={imeis[rang] ?? ""}
              placeholder="Non renseigné"
              inputMode="numeric"
              autoComplete="off"
              maxLength={20}
              className="h-9 pr-9 text-base md:text-sm"
            />
            <button
              type="button"
              onClick={() => setCamera(camera === rang ? undefined : rang)}
              aria-expanded={camera === rang}
              aria-label={`Scanner l'IMEI ${rang + 1} avec la caméra`}
              className="absolute top-0 right-0 flex h-full w-9 items-center justify-center rounded-lg text-muted-foreground outline-none focus-visible:ring-3 focus-visible:ring-ring/50"
            >
              <ScanBarcode aria-hidden className="size-4" />
            </button>
          </div>
        </div>
      ))}
      {camera !== undefined && (
        <div className="col-span-full">
          <Lecteur
            attendu={/^\d{15}$/}
            consigne="Placez le code-barres de l'IMEI devant la caméra."
            onCode={(lu) => {
              const champ = formulaire.current?.querySelector<HTMLInputElement>(`#imei-${camera}`);
              if (champ) champ.value = lu;
              setCamera(undefined);
              envoyer();
            }}
          />
        </div>
      )}
      {message && (
        <p role="status" className="col-span-full text-sm font-semibold">
          {message}
        </p>
      )}
    </form>
  );
}

/** Le menu à trois points du panneau : ce que la planche ne montre pas en permanence. */
export function Panneau({ titre, menu, children }: { titre: string; menu?: React.ReactNode; children: React.ReactNode }) {
  const [ouvert, setOuvert] = useState(false);
  return (
    <section id="suivi" className="grid min-w-0 gap-4 rounded-xl border bg-card p-4 shadow-xs sm:p-5">
      <div className="flex items-center justify-between gap-3">
        <h2 className="text-base font-bold">{titre}</h2>
        {menu && (
          <button
            type="button"
            onClick={() => setOuvert(!ouvert)}
            aria-expanded={ouvert}
            aria-label="Autres actions"
            className="flex size-8 items-center justify-center rounded-lg outline-none hover:bg-muted focus-visible:ring-3 focus-visible:ring-ring/50"
          >
            <EllipsisVertical aria-hidden className="size-4" />
          </button>
        )}
      </div>
      {ouvert && <div className="grid gap-3 rounded-lg border bg-muted p-3 text-sm">{menu}</div>}
      {children}
    </section>
  );
}

export function Actions({ code, transfert }: { code?: string; transfert?: string }) {
  return (
    <div className="grid grid-cols-2 gap-2.5">
      {code && (
        <a href={pdf(code, "barres")} target="_blank" className={cn(buttonVariants({ variant: "outline" }), "h-9")}>
          <Printer aria-hidden />
          Réimprimer
        </a>
      )}
      {transfert && (
        <Link href={transfert} className={cn(buttonVariants(), "col-start-2 h-9")}>
          <ArrowRightLeft aria-hidden />
          Transférer
        </Link>
      )}
    </div>
  );
}
