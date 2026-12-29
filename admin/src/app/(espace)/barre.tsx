"use client";

import {
  BookOpen,
  Boxes,
  ChartColumn,
  ClipboardList,
  History,
  LayoutDashboard,
  LogOut,
  Settings,
  ShoppingBag,
  Truck,
  Undo2,
  Users,
  Wallet,
} from "lucide-react";
import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import {
  Sidebar,
  SidebarContent,
  SidebarFooter,
  SidebarGroup,
  SidebarGroupLabel,
  SidebarHeader,
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  useSidebar,
} from "@/components/ui/sidebar";
import { seDeconnecter } from "../connexion/actions";
import logo from "../logo.png";

// Le menu de la maquette, à la lettre.
const GROUPES = [
  {
    titre: "Activité",
    entrees: [
      { chemin: "/", libelle: "Tableau de bord", Icone: LayoutDashboard },
      { chemin: "/ventes", libelle: "Ventes", Icone: ShoppingBag },
      { chemin: "/versements", libelle: "Versements", Icone: Wallet },
      { chemin: "/analyses", libelle: "Rapports", Icone: ChartColumn },
    ],
  },
  {
    titre: "Gestion du stock",
    entrees: [
      { chemin: "/stock", libelle: "Stock", Icone: Boxes },
      { chemin: "/catalogue", libelle: "Catalogue", Icone: BookOpen },
      { chemin: "/envois", libelle: "Envois", Icone: Truck },
      { chemin: "/inventaires", libelle: "Inventaires", Icone: ClipboardList },
      { chemin: "/retours", libelle: "Retours", Icone: Undo2 },
    ],
  },
  {
    titre: "Administration",
    entrees: [
      { chemin: "/vendeurs", libelle: "Équipe et boutiques", Icone: Users },
      { chemin: "/historique", libelle: "Historique", Icone: History },
    ],
  },
];
const PIED = [{ chemin: "/parametres", libelle: "Paramètres", Icone: Settings }];

const BOUTON = "h-10 gap-3 px-3 font-medium md:h-9 [&_svg]:size-[18px] data-active:font-semibold";

export function Barre() {
  const chemin = usePathname();
  const { setOpenMobile } = useSidebar();
  const ouverte = (cible: string) => chemin === cible || (cible !== "/" && chemin.startsWith(`${cible}/`));
  const fermer = () => setOpenMobile(false);
  const lien = ({ chemin: cible, libelle, Icone }: (typeof PIED)[number]) => (
    <SidebarMenuItem key={cible}>
      <SidebarMenuButton
        render={<Link href={cible} onClick={fermer} aria-current={ouverte(cible) ? "page" : undefined} />}
        isActive={ouverte(cible)}
        className={BOUTON}
      >
        <Icone aria-hidden />
        <span>{libelle}</span>
      </SidebarMenuButton>
    </SidebarMenuItem>
  );
  return (
    <Sidebar>
      <SidebarHeader>
        <Link href="/" onClick={fermer} className="flex justify-center rounded-md bg-white py-1">
          <Image src={logo} alt="Playland" priority className="w-28" />
        </Link>
      </SidebarHeader>
      <SidebarContent className="gap-0">
        <nav aria-label="Navigation principale">
          {GROUPES.map(({ titre, entrees }) => (
            <SidebarGroup key={titre} className="py-1">
              <SidebarGroupLabel className="h-7 text-[11px] tracking-wide text-muted-foreground uppercase">
                {titre}
              </SidebarGroupLabel>
              <SidebarMenu>{entrees.map(lien)}</SidebarMenu>
            </SidebarGroup>
          ))}
        </nav>
        <SidebarMenu className="mt-3 border-t px-2 pt-3">
          {PIED.map(lien)}
          <SidebarMenuItem>
            <form action={seDeconnecter}>
              <SidebarMenuButton type="submit" className={BOUTON}>
                <LogOut aria-hidden />
                <span>Déconnexion</span>
              </SidebarMenuButton>
            </form>
          </SidebarMenuItem>
        </SidebarMenu>
      </SidebarContent>
      <SidebarFooter />
    </Sidebar>
  );
}
