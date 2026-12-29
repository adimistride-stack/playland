"use client";

import { Menu } from "@base-ui/react/menu";
import { Bell, ChevronDown, ChevronRight, LogOut, Moon, Settings, Store } from "lucide-react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { createContext, useContext, useEffect, useState } from "react";
import { SidebarInset, SidebarProvider, SidebarTrigger } from "@/components/ui/sidebar";
import type { Tache } from "@/lib/pilotage-accueil";
import { THEME } from "@/lib/session";
import { seDeconnecter } from "../connexion/actions";
import { Barre } from "./barre";

type Points = { id: string; nom: string }[];
type Props = { nom: string; points: Points; boutique: string; cookie: string; taches: Tache[] };

const SECTIONS: Record<string, string> = {
  envois: "Envois",
  ventes: "Ventes",
  inventaires: "Inventaires",
  retours: "Retours",
  versements: "Versements",
  historique: "Historique",
};
// Ces listes-là gardent le choix de boutique ; leurs fiches, et les autres sections, ont le fil d'Ariane.
const LISTES = ["envois", "ventes"];

const Lieu = createContext<(nom: string) => void>(() => {});

/** À poser dans une fiche pour écrire sa boutique dans le fil d'Ariane de l'en-tête. */
export function LieuAriane({ nom }: { nom: string }) {
  const ecrire = useContext(Lieu);
  useEffect(() => {
    ecrire(nom);
    return () => ecrire("");
  }, [ecrire, nom]);
  return null;
}

/** La section à écrire dans le fil d'Ariane, ou null quand l'en-tête montre le choix de boutique. */
function sectionDe(chemin: string) {
  const [, section, fiche] = chemin.split("/");
  return SECTIONS[section] && (fiche || !LISTES.includes(section)) ? section : null;
}

export function Cadre({ children, ...props }: Props & { children: React.ReactNode }) {
  const chemin = usePathname();
  const section = sectionDe(chemin);
  const [lieu, setLieu] = useState("");
  // La barre latérale reste toujours affichée ; sur téléphone, elle s'ouvre par son bouton.
  return (
    <SidebarProvider open>
      <Lieu value={setLieu}>
        <Barre />
        <SidebarInset className="min-w-0">
          <Entete {...props} section={section} lieu={lieu} />
          <div className="w-full min-w-0 p-4 md:p-6">{children}</div>
        </SidebarInset>
      </Lieu>
    </SidebarProvider>
  );
}

function changerTheme() {
  const sombre = document.documentElement.classList.toggle("sombre");
  document.cookie = `${THEME}=${sombre ? "sombre" : "clair"}; path=/; max-age=31536000; samesite=lax`;
}

/** Le point de vente regardé ; `discret` l'écrit comme le second niveau du fil d'Ariane. */
function ChoixBoutique({ points, boutique, cookie, discret }: Omit<Props, "nom" | "taches"> & { discret?: boolean }) {
  const router = useRouter();
  return (
    <label className="relative flex min-w-0 items-center gap-2">
      {!discret && <Store aria-hidden className="size-[18px] shrink-0" />}
      <select
        aria-label="Point de vente"
        value={boutique}
        onChange={(e) => {
          document.cookie = `${cookie}=${e.target.value}; path=/; max-age=31536000; samesite=lax`;
          router.refresh();
        }}
        className={
          discret
            ? "field-sizing-content max-w-full min-w-0 cursor-pointer appearance-none truncate bg-transparent text-muted-foreground outline-none focus-visible:underline"
            : "field-sizing-content max-w-full min-w-0 cursor-pointer appearance-none truncate bg-transparent pr-6 font-semibold outline-none focus-visible:underline"
        }
      >
        <option value="">Tous les points de vente</option>
        {points.map(({ id, nom }) => (
          <option key={id} value={id}>
            {nom}
          </option>
        ))}
      </select>
      {!discret && <ChevronDown aria-hidden className="pointer-events-none absolute right-0 size-4" />}
    </label>
  );
}

const PANNEAU = "z-50 min-w-64 rounded-lg border bg-card p-1 text-sm shadow-md outline-none";
const ARTICLE =
  "flex w-full cursor-pointer items-center gap-3 rounded-md px-3 py-2 text-left outline-none data-highlighted:bg-muted";

const LUS = "notifications-lues";

/** Une ligne ouverte disparaît de la cloche ; elle revient quand il y a du nouveau. */
function useNonLues(taches: Tache[]) {
  const [lus, setLus] = useState<string[] | null>(null);
  // Lu après l'affichage : le serveur ne connaît pas ce navigateur.
  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect
    setLus(JSON.parse(localStorage.getItem(LUS) ?? "[]") as string[]);
  }, []);
  const cle = (t: Tache, element: string) => `${t.cle}:${element}`;
  const nonLues = (lus === null ? [] : taches)
    .map((t) => ({ ...t, nombre: t.elements.filter((e) => !lus!.includes(cle(t, e))).length }))
    .filter(({ nombre }) => nombre > 0);
  const lire = (t: Tache) => {
    const suite = [...new Set([...(lus ?? []), ...t.elements.map((e) => cle(t, e))])].slice(-2000);
    localStorage.setItem(LUS, JSON.stringify(suite));
    setLus(suite);
  };
  return { nonLues, lire };
}

function Cloche({ taches }: { taches: Tache[] }) {
  const { nonLues, lire } = useNonLues(taches);
  const total = nonLues.reduce((n, t) => n + t.nombre, 0);
  return (
    <Menu.Root>
      <Menu.Trigger
        aria-label={`Notifications : ${total}`}
        className="relative flex size-10 shrink-0 cursor-pointer items-center justify-center rounded-lg hover:bg-muted md:size-9"
      >
        <Bell aria-hidden className="size-5" />
        {total > 0 && <span className="absolute top-2 right-2 size-2 rounded-full bg-destructive" />}
      </Menu.Trigger>
      <Menu.Portal>
        <Menu.Positioner align="end" sideOffset={6} className="z-50">
          <Menu.Popup className={PANNEAU}>
            {nonLues.length === 0 && <p className="px-3 py-2 text-muted-foreground">Aucune notification.</p>}
            {nonLues.map((t) => (
              <Menu.LinkItem
                key={t.cle}
                closeOnClick
                onClick={() => lire(t)}
                className={ARTICLE}
                render={<Link href={t.chemin} />}
              >
                <span className="mr-auto">{t.libelle}</span>
                <span className="font-bold">{t.nombre}</span>
              </Menu.LinkItem>
            ))}
          </Menu.Popup>
        </Menu.Positioner>
      </Menu.Portal>
    </Menu.Root>
  );
}

function Profil({ nom }: { nom: string }) {
  const initiales = nom.split(/\s+/).map((mot) => mot.charAt(0)).join("").slice(0, 2).toUpperCase();
  return (
    <Menu.Root>
      <Menu.Trigger
        aria-label={`Compte de ${nom}`}
        className="flex min-w-0 shrink-0 cursor-pointer items-center gap-3 rounded-lg p-1 text-left hover:bg-muted"
      >
        <span
          aria-hidden
          className="flex size-9 shrink-0 items-center justify-center rounded-full bg-accent text-xs font-bold text-accent-foreground"
        >
          {initiales}
        </span>
        <span className="hidden min-w-0 text-sm leading-tight sm:grid">
          <span className="truncate font-semibold">{nom}</span>
          <span className="truncate text-muted-foreground">Administrateur</span>
        </span>
        <ChevronDown aria-hidden className="hidden size-4 sm:block" />
      </Menu.Trigger>
      <Menu.Portal>
        <Menu.Positioner align="end" sideOffset={6} className="z-50">
          <Menu.Popup className={PANNEAU}>
            <Menu.LinkItem closeOnClick className={ARTICLE} render={<Link href="/parametres" />}>
              <Settings aria-hidden className="size-4" />
              Paramètres
            </Menu.LinkItem>
            <Menu.Item className={ARTICLE} onClick={changerTheme}>
              <Moon aria-hidden className="size-4" />
              Changer de thème
            </Menu.Item>
            <Menu.Item className={ARTICLE} onClick={() => void seDeconnecter()}>
              <LogOut aria-hidden className="size-4" />
              Déconnexion
            </Menu.Item>
          </Menu.Popup>
        </Menu.Positioner>
      </Menu.Portal>
    </Menu.Root>
  );
}

function Entete({ nom, taches, section, lieu, ...choix }: Props & { section: string | null; lieu: string }) {
  return (
    <header className="sticky top-0 z-10 flex h-16 min-w-0 items-center gap-2 border-b bg-card px-2 md:gap-4 md:px-6">
      <SidebarTrigger className="size-10 shrink-0 md:hidden" />
      {section ? (
        <nav aria-label="Fil d'Ariane" className="flex min-w-0 items-center gap-2 text-sm">
          <Link href={`/${section}`} className="shrink-0 font-semibold text-accent-foreground">
            {SECTIONS[section]}
          </Link>
          <ChevronRight aria-hidden className="size-4 shrink-0 text-muted-foreground" />
          {lieu ? <span className="truncate text-muted-foreground">{lieu}</span> : <ChoixBoutique {...choix} discret />}
        </nav>
      ) : (
        <div className="min-w-0 text-sm">
          <ChoixBoutique {...choix} />
        </div>
      )}
      <div className="ml-auto flex shrink-0 items-center gap-1 md:gap-3">
        <Cloche taches={taches} />
        <span aria-hidden className="h-8 border-l" />
        <Profil nom={nom} />
      </div>
    </header>
  );
}
