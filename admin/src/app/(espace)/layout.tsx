import { cookies } from "next/headers";
import { SidebarInset, SidebarProvider, SidebarTrigger } from "@/components/ui/sidebar";
import { TooltipProvider } from "@/components/ui/tooltip";
import { exigerAdministrateur } from "@/lib/compte";
import { REPLI_BARRE } from "@/lib/session";
import { Barre } from "./barre";

export default async function Espace({ children }: LayoutProps<"/">) {
  const { compte } = await exigerAdministrateur();
  const depliee = (await cookies()).get(REPLI_BARRE)?.value !== "false";
  return (
    <TooltipProvider>
      <SidebarProvider defaultOpen={depliee}>
        <Barre nom={compte.nom} />
        <SidebarInset>
          <header className="p-2">
            <SidebarTrigger className="size-11" />
          </header>
          <div className="w-full max-w-5xl px-4 pb-8 md:px-8">{children}</div>
        </SidebarInset>
      </SidebarProvider>
    </TooltipProvider>
  );
}
