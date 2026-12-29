import { lirePhoto } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";

export async function GET(_: Request, { params }: RouteContext<"/photos/signalements/[fichier]">) {
  const { client } = await exigerAdministrateur();
  const photo = await lirePhoto(client, (await params).fichier, "signalements");
  if (!photo) return new Response(null, { status: 404 });
  return new Response(photo, {
    headers: { "Content-Type": "image/jpeg", "Cache-Control": "private, max-age=31536000, immutable" },
  });
}
