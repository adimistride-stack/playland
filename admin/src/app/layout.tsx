import type { Metadata } from "next";
import localFont from "next/font/local";
import Image from "next/image";
import logo from "./logo.png";
import "./globals.css";

const manrope = localFont({ src: "./manrope.woff2", weight: "200 800", variable: "--police-manrope" });

export const metadata: Metadata = {
  title: "Playland, administration",
  description: "Suivi du stock, des ventes et des bénéfices Playland",
  robots: { index: false, follow: false },
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="fr" className={manrope.variable}>
      <body className="font-sans antialiased">
        <main className="mx-auto flex min-h-dvh max-w-md flex-col justify-center gap-6 p-6">
          {/* Le violet du logo n'est lisible que sur fond blanc, même en thème sombre. */}
          <div className="rounded-lg bg-white p-4">
            <Image
              src={logo}
              alt="Playland, électronique et multimédia"
              className="mx-auto h-40 w-auto"
              priority
            />
          </div>
          <h1 className="text-2xl font-bold">Espace administrateur</h1>
          {children}
        </main>
      </body>
    </html>
  );
}
