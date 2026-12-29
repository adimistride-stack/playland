"use client";

import {
  Boxes,
  ChartColumn,
  ClipboardList,
  Coins,
  LayoutDashboard,
  Package,
  QrCode,
  Receipt,
  Store,
  TrendingDown,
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
  SidebarGroup,
  SidebarHeader,
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  useSidebar,
} from "@/components/ui/sidebar";
import symbole from "../symbole.png";

const ENTREES = [
  { chemin: "/", libelle: "Tableau de bord", Icone: LayoutDashboard },
  { chemin: "/ventes", libelle: "Ventes", Icone: Receipt },
  { chemin: "/retours", libelle: "Retours", Icone: Undo2 },
  { chemin: "/analyses", libelle: "Analyses", Icone: ChartColumn },
  { chemin: "/pertes", libelle: "Pertes", Icone: TrendingDown },
  { chemin: "/versements", libelle: "Versements", Icone: Wallet },
  { chemin: "/catalogue", libelle: "Catalogue", Icone: Package },
  { chemin: "/stock", libelle: "Stock", Icone: Boxes },
  { chemin: "/inventaires", libelle: "Inventaires", Icone: ClipboardList },
  { chemin: "/envois", libelle: "Envois", Icone: Truck },
  { chemin: "/etiquettes", libelle: "Étiquettes", Icone: QrCode },
  { chemin: "/devises", libelle: "Devises et taux", Icone: Coins },
  { chemin: "/points-de-vente", libelle: "Points de vente", Icone: Store },
  { chemin: "/vendeurs", libelle: "Vendeurs", Icone: Users },
];

export function Barre() {
  const chemin = usePathname();
  const { setOpenMobile } = useSidebar();
  const ouverte = (cible: string) => chemin === cible || (cible !== "/" && chemin.startsWith(`${cible}/`));
  const fermer = () => setOpenMobile(false);
  return (
    <Sidebar collapsible="icon">
      <SidebarHeader>
        <SidebarMenu>
          <SidebarMenuItem>
            <SidebarMenuButton size="lg" render={<Link href="/" onClick={fermer} />} tooltip="Playland">
              <span className="flex size-8 shrink-0 items-center justify-center rounded-md bg-white">
                <Image src={symbole} alt="" className="w-7" />
              </span>
              <span className="text-base font-bold">Playland</span>
            </SidebarMenuButton>
          </SidebarMenuItem>
        </SidebarMenu>
      </SidebarHeader>
      <SidebarContent>
        <nav aria-label="Navigation principale">
          <SidebarGroup>
            <SidebarMenu className="gap-1.5">
              {ENTREES.map(({ chemin: cible, libelle, Icone }) => (
                <SidebarMenuItem key={cible}>
                  <SidebarMenuButton
                    render={
                      <Link href={cible} onClick={fermer} aria-current={ouverte(cible) ? "page" : undefined} />
                    }
                    isActive={ouverte(cible)}
                    tooltip={libelle}
                    className="h-10 md:h-9"
                  >
                    <Icone aria-hidden />
                    <span>{libelle}</span>
                  </SidebarMenuButton>
                </SidebarMenuItem>
              ))}
            </SidebarMenu>
          </SidebarGroup>
        </nav>
      </SidebarContent>
    </Sidebar>
  );
}
