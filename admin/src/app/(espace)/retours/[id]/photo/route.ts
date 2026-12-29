import { exigerAdministrateur } from "@/lib/compte";

// La photo jointe au retour, avec les droits du compte connecté.
export async function GET(_: Request, { params }: RouteContext<"/retours/[id]/photo">) {
  const { client } = await exigerAdministrateur();
  const { id } = await params;
  if (!/^[0-9a-f-]{36}$/i.test(id)) return new Response(null, { status: 404 });
  const { data } = await client.storage.from("retours").download(id);
  if (!data) return new Response(null, { status: 404 });
  return new Response(data, {
    headers: { "Content-Type": "image/jpeg", "Cache-Control": "private, max-age=31536000, immutable" },
  });
}
