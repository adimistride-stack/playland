import type { Metadata } from "next";
import localFont from "next/font/local";
import "./globals.css";

const manrope = localFont({ src: "./manrope.woff2", weight: "200 800", variable: "--police-manrope" });

export const metadata: Metadata = {
  title: { default: "Playland, administration", template: "%s - Playland" },
  description: "Suivi du stock, des ventes et des bénéfices Playland",
  robots: { index: false, follow: false },
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="fr" className={manrope.variable}>
      <body>{children}</body>
    </html>
  );
}
