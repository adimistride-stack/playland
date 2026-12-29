import { redirect } from "next/navigation";

/** La fiche d'un modèle s'affiche à côté de la liste. */
export default async function FicheModele({ params }: PageProps<"/catalogue/[id]">) {
  redirect(`/catalogue?modele=${encodeURIComponent((await params).id)}`);
}
