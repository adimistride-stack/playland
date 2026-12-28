import { connection } from "next/server";
import { lireDevises } from "@/lib/devises";
import { serveur } from "@/lib/serveur";

export default async function Accueil() {
  await connection();
  const devises = await lireDevises(serveur());

  if (devises.length === 0) {
    return <p>Le serveur répond, mais aucune devise n&apos;est enregistrée.</p>;
  }
  return (
    <section>
      <p className="mb-2 text-discret">Serveur connecté. Devises disponibles :</p>
      <ul>
        {devises.map(({ code, libelle }) => (
          <li key={code} className="flex border-t border-trait py-3">
            <span className="w-16 font-semibold">{code}</span>
            {libelle}
          </li>
        ))}
      </ul>
    </section>
  );
}
