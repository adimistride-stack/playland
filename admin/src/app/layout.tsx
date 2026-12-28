import type { Metadata } from "next";
import localFont from "next/font/local";
import { cookies } from "next/headers";
import { THEME } from "@/lib/session";
import { cn } from "cn";
import "./globals.css";

const manrope = localFont({ src: "./manrope.woff2", weight: "200 800", variable: "--police-manrope" });

export const metadata: Metadata = {
  title: { default: "Playland, administration", template: "%s - Playland" },
  description: "Suivi du stock, des ventes et des bénéfices Playland",
  robots: { index: false, follow: false },
};

export default async function RootLayout({ children }: LayoutProps<"/">) {
  const sombre = (await cookies()).get(THEME)?.value === "sombre";
  return (
    <html lang="fr" className={cn(manrope.variable, sombre && "sombre")}>
      <body>{children}</body>
    </html>
  );
}
