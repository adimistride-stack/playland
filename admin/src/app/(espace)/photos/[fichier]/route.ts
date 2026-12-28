import { lirePhoto } from "@/lib/catalogue";
import { exigerAdministrateur } from "@/lib/compte";

// Le navigateur ne parle qu'à Next : la photo passe par ici, avec les droits du compte connecté.
export async function GET(_: Request, { params }: RouteContext<"/photos/[fichier]">) {
  const { client } = await exigerAdministrateur();
  const photo = await lirePhoto(client, (await params).fichier);
  if (!photo) return new Response(null, { status: 404 });
  // Une nouvelle photo reçoit un nouveau nom : celle-ci ne change jamais.
  return new Response(photo, {
    headers: { "Content-Type": "image/jpeg", "Cache-Control": "private, max-age=31536000, immutable" },
  });
}
