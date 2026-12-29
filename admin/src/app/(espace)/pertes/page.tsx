import { redirect } from "next/navigation";

// Les pertes ont rejoint la page Rapports.
export default function Pertes() {
  redirect("/analyses?onglet=pertes");
}
