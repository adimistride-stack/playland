import { cookies } from "next/headers";
import { SidebarInset, SidebarProvider } from "@/components/ui/sidebar";
import { TooltipProvider } from "@/components/ui/tooltip";
import { exigerAdministrateur } from "@/lib/compte";
import { REPLI_BARRE } from "@/lib/session";
import { Barre } from "./barre";
import { Entete } from "./entete";

export default async function Espace({ children }: LayoutProps<"/">) {
  const { compte } = await exigerAdministrateur();
  const depliee = (await cookies()).get(REPLI_BARRE)?.value !== "false";
  return (
    <TooltipProvider>
      <SidebarProvider defaultOpen={depliee}>
        <Barre />
        <SidebarInset>
          <Entete nom={compte.nom} />
          <div className="w-full p-4 md:p-6">{children}</div>
        </SidebarInset>
      </SidebarProvider>
    </TooltipProvider>
  );
}
