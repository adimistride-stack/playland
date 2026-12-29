import { lirePhoto } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";

export async function GET(_: Request, { params }: RouteContext<"/photos/defauts/[fichier]">) {
  const { client } = await exigerAdministrateur();
  const photo = await lirePhoto(client, (await params).fichier, "defauts");
  if (!photo) return new Response(null, { status: 404 });
  return new Response(photo, {
    headers: { "Content-Type": "image/jpeg", "Cache-Control": "private, max-age=31536000, immutable" },
  });
}
