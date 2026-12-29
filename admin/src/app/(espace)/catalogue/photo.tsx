"use client";

import { ImageIcon } from "lucide-react";
import Image from "next/image";
import { useState } from "react";
import { buttonVariants } from "@/components/ui/button";
import { Label } from "@/components/ui/label";
import { cn } from "cn";

const COTE = 1024;

/** Une photo de téléphone pèse plusieurs Mo : elle est réduite ici, pour le réseau des vendeurs. */
async function reduire(fichier: File): Promise<Blob> {
  const image = await createImageBitmap(fichier);
  const echelle = Math.min(1, COTE / Math.max(image.width, image.height));
  const toile = document.createElement("canvas");
  toile.width = Math.round(image.width * echelle);
  toile.height = Math.round(image.height * echelle);
  const dessin = toile.getContext("2d");
  if (!dessin) throw new Error("Dessin impossible");
  dessin.fillStyle = "#ffffff";
  dessin.fillRect(0, 0, toile.width, toile.height);
  dessin.drawImage(image, 0, 0, toile.width, toile.height);
  image.close();
  return new Promise((rendre, refuser) =>
    toile.toBlob((photo) => (photo ? rendre(photo) : refuser(new Error("Photo illisible"))), "image/jpeg", 0.8),
  );
}

export function ChampPhoto({ actuelle, onPhoto }: { actuelle: string | null; onPhoto: (photo: Blob) => void }) {
  const [apercu, setApercu] = useState(actuelle && `/photos/${actuelle}`);
  const [erreur, setErreur] = useState(false);

  const choisir = async (fichier?: File) => {
    if (!fichier) return;
    try {
      const photo = await reduire(fichier);
      if (apercu?.startsWith("blob:")) URL.revokeObjectURL(apercu);
      setApercu(URL.createObjectURL(photo));
      setErreur(false);
      onPhoto(photo);
    } catch {
      setErreur(true);
    }
  };

  return (
    <div className="grid gap-2">
      <Label htmlFor="choix-photo">Photo (facultative)</Label>
      <div className="relative flex items-center gap-3">
        {apercu ? (
          <Image
            src={apercu}
            alt="Photo du modèle"
            width={48}
            height={48}
            unoptimized
            className="size-9 shrink-0 rounded-lg border bg-white object-contain"
          />
        ) : (
          <span className="flex size-9 shrink-0 items-center justify-center rounded-lg border border-dashed border-input">
            <ImageIcon aria-hidden className="size-5 text-muted-foreground" />
          </span>
        )}
        {/* Le bouton du navigateur s'affiche dans la langue du navigateur : le nôtre le remplace. */}
        <input
          id="choix-photo"
          type="file"
          accept="image/jpeg,image/png,image/webp"
          onChange={(evenement) => choisir(evenement.target.files?.[0])}
          className="peer sr-only"
        />
        <label
          htmlFor="choix-photo"
          className={cn(
            buttonVariants({ variant: "outline" }),
            "h-10 md:h-9 flex-auto cursor-pointer px-4 md:flex-none peer-focus-visible:border-ring peer-focus-visible:ring-3 peer-focus-visible:ring-ring/50",
          )}
        >
          {apercu ? "Changer la photo" : "Choisir une photo"}
        </label>
      </div>
      {erreur && (
        <p role="alert" className="text-sm font-semibold text-destructive">
          Cette photo ne peut pas être lue. Choisissez-en une autre.
        </p>
      )}
    </div>
  );
}
