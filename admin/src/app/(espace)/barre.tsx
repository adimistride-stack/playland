"use client";

import { LayoutDashboard, LogOut, Store, Users } from "lucide-react";
import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import {
  Sidebar,
  SidebarContent,
  SidebarFooter,
  SidebarGroup,
  SidebarHeader,
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  useSidebar,
} from "@/components/ui/sidebar";
import { seDeconnecter } from "../connexion/actions";
import symbole from "../symbole.png";

const ENTREES = [
  { chemin: "/", libelle: "Tableau de bord", Icone: LayoutDashboard },
  { chemin: "/points-de-vente", libelle: "Points de vente", Icone: Store },
  { chemin: "/vendeurs", libelle: "Vendeurs", Icone: Users },
];

export function Barre({ nom }: { nom: string }) {
  const chemin = usePathname();
  const { setOpenMobile } = useSidebar();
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
            <SidebarMenu>
              {ENTREES.map(({ chemin: cible, libelle, Icone }) => (
                <SidebarMenuItem key={cible}>
                  <SidebarMenuButton
                    render={
                      <Link href={cible} onClick={fermer} aria-current={chemin === cible ? "page" : undefined} />
                    }
                    isActive={chemin === cible}
                    tooltip={libelle}
                    className="h-11"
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
      <SidebarFooter>
        <div className="grid px-2 text-sm group-data-[collapsible=icon]:hidden">
          <span className="truncate font-semibold">{nom}</span>
          <span className="text-muted-foreground">Administrateur</span>
        </div>
        <form action={seDeconnecter}>
          <SidebarMenu>
            <SidebarMenuItem>
              <SidebarMenuButton type="submit" tooltip="Se déconnecter" className="h-11">
                <LogOut aria-hidden />
                <span>Se déconnecter</span>
              </SidebarMenuButton>
            </SidebarMenuItem>
          </SidebarMenu>
        </form>
      </SidebarFooter>
    </Sidebar>
  );
}
