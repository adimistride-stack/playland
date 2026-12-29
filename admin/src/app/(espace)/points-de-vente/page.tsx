import { redirect } from "next/navigation";

// Les points de vente ont rejoint « Équipe et boutiques ».
export default function PointsDeVente() {
  redirect("/vendeurs");
}
