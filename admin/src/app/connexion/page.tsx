import type { Metadata } from "next";
import Image from "next/image";
import logo from "../logo.png";
import { Formulaire } from "./formulaire";

export const metadata: Metadata = { title: "Connexion" };

export default function Connexion() {
  return (
    <main className="mx-auto flex min-h-dvh max-w-sm flex-col justify-center gap-6 p-6">
      {/* Le violet du logo n'est lisible que sur fond blanc, même en thème sombre. */}
      <div className="rounded-lg bg-white p-4">
        <Image src={logo} alt="Playland, électronique et multimédia" className="mx-auto h-32 w-auto" priority />
      </div>
      <h1 className="text-2xl font-bold">Espace administrateur</h1>
      <Formulaire />
      <p className="text-sm text-muted-foreground">
        Vous êtes vendeur ? Utilisez l&apos;application Playland sur votre téléphone Android.
      </p>
    </main>
  );
}
