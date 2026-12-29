"use client";

import { LogOut, Moon, Sun } from "lucide-react";
import { Button } from "@/components/ui/button";
import { SidebarTrigger } from "@/components/ui/sidebar";
import { THEME } from "@/lib/session";
import { seDeconnecter } from "../connexion/actions";

function changerTheme() {
  const sombre = document.documentElement.classList.toggle("sombre");
  document.cookie = `${THEME}=${sombre ? "sombre" : "clair"}; path=/; max-age=31536000; samesite=lax`;
}

export function Entete({ nom }: { nom: string }) {
  return (
    <header className="sticky top-0 z-10 flex h-16 items-center gap-2 border-b bg-card px-2 md:px-4">
      <SidebarTrigger className="size-10 md:size-9" />
      <div className="ml-auto flex min-w-0 items-center gap-2 sm:gap-3">
        <Button variant="ghost" onClick={changerTheme} aria-label="Changer de thème" className="size-10 md:size-9">
          <Moon aria-hidden className="size-5 dark:hidden" />
          <Sun aria-hidden className="hidden size-5 dark:block" />
        </Button>
        <span
          aria-hidden
          className="flex size-9 shrink-0 items-center justify-center rounded-full bg-primary font-semibold text-primary-foreground"
        >
          {nom.charAt(0).toUpperCase()}
        </span>
        <div className="grid min-w-0 text-sm leading-tight">
          <span className="truncate font-semibold">{nom}</span>
          <span className="truncate text-muted-foreground">Administrateur</span>
        </div>
        <form action={seDeconnecter}>
          <Button type="submit" variant="outline" className="h-10 md:h-9 px-3">
            <LogOut aria-hidden className="size-4" />
            <span className="max-md:sr-only">Se déconnecter</span>
          </Button>
        </form>
      </div>
    </header>
  );
}
