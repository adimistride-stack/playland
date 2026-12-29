import type { Metadata } from "next";
import Image from "next/image";
import logo from "../logo.png";
import { Formulaire } from "./formulaire";

export const metadata: Metadata = { title: "Connexion" };

export default function Connexion() {
  return (
    <main className="flex min-h-dvh flex-col md:grid md:grid-cols-2">
      {/* Le logo n'est lisible que sur fond blanc, même en thème sombre. */}
      <div className="flex items-center justify-center bg-white p-6">
        <Image src={logo} alt="Playland, électronique et multimédia" className="h-32 w-auto md:h-auto md:w-full md:max-w-md" priority />
      </div>
      <div className="flex items-center justify-center p-6 md:p-12">
        <div className="flex w-full max-w-md flex-col gap-6">
          <h1 className="text-2xl font-bold">Espace administrateur</h1>
          <Formulaire />
          <p className="text-sm text-muted-foreground">
            Vendeur ? Utilisez l&apos;application Playland sur Android.
          </p>
        </div>
      </div>
    </main>
  );
}
