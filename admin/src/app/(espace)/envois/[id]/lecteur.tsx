"use client";

import { useEffect, useEffectEvent, useRef, useState } from "react";

const ETIQUETTE = /^(PL[0-9A-Z]{8}|ST-\d{4,8})$/;
const PAUSE = 150;
/** Une étiquette restée devant la caméra ne repart pas à chaque image. */
const REPOS = 3000;

/** Lit les étiquettes Playland avec l'appareil photo, sur tous les navigateurs, iPhone compris. */
export function Lecteur({
  onCode,
  attendu = ETIQUETTE,
  consigne = "Placez l'étiquette Playland devant la caméra.",
  formats = ["QRCode", "Code128"],
}: {
  onCode: (code: string) => void;
  /** Les autres codes passés devant la caméra sont ignorés. */
  attendu?: RegExp;
  consigne?: string;
  formats?: ("QRCode" | "Code128" | "EAN13" | "EAN8" | "UPCA")[];
}) {
  const video = useRef<HTMLVideoElement>(null);
  const [erreur, setErreur] = useState("");
  const signaler = useEffectEvent(onCode);
  const retenu = useEffectEvent((texte: string) => attendu.test(texte));
  const cherches = useEffectEvent(() => formats);

  useEffect(() => {
    const ecran = video.current;
    let ferme = false;
    let flux: MediaStream | undefined;
    const vus = new Map<string, number>();

    async function lire() {
      const { prepareZXingModule, readBarcodes } = await import("zxing-wasm/reader");
      // Le lecteur vient du site lui-même, pas d'un serveur tiers.
      const programme = new URL("zxing-wasm/reader/zxing_reader.wasm", import.meta.url).href;
      prepareZXingModule({ overrides: { locateFile: () => programme } });
      flux = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: "environment", width: { ideal: 1280 }, height: { ideal: 720 } },
      });
      if (ferme || !ecran) return arreter();
      ecran.srcObject = flux;
      await ecran.play();
      const toile = document.createElement("canvas");
      const dessin = toile.getContext("2d", { willReadFrequently: true });
      while (!ferme && dessin) {
        toile.width = ecran.videoWidth;
        toile.height = ecran.videoHeight;
        if (toile.width) {
          dessin.drawImage(ecran, 0, 0);
          const image = dessin.getImageData(0, 0, toile.width, toile.height);
          const lus = await readBarcodes(image, { formats: cherches(), maxNumberOfSymbols: 4 });
          for (const { text } of lus) {
            if (ferme || !retenu(text)) continue;
            const maintenant = Date.now();
            if (maintenant - (vus.get(text) ?? 0) > REPOS) signaler(text);
            vus.set(text, maintenant);
          }
        }
        await new Promise((suite) => setTimeout(suite, PAUSE));
      }
    }
    const arreter = () => flux?.getTracks().forEach((piste) => piste.stop());

    lire().catch((cause) => {
      if (ferme) return;
      arreter();
      console.error(cause);
      setErreur(
        cause instanceof DOMException && cause.name === "NotAllowedError"
          ? "L'accès à la caméra est refusé. Autorisez-la dans les réglages du navigateur."
          : "La caméra ne s'ouvre pas sur cet appareil. Utilisez une douchette ou tapez le code.",
      );
    });
    return () => {
      ferme = true;
      arreter();
    };
  }, []);

  if (erreur) {
    return (
      <p role="alert" className="text-sm font-semibold text-destructive">
        {erreur}
      </p>
    );
  }
  return (
    <figure className="grid gap-2">
      <video ref={video} muted playsInline className="max-h-[60vh] min-h-48 w-full rounded-lg bg-black object-contain" />
      <figcaption className="text-sm text-muted-foreground">{consigne}</figcaption>
    </figure>
  );
}
