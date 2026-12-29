import { ArrowLeft, Check, CircleAlert, Info, Smartphone } from "lucide-react";
import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { cn } from "cn";
import { reference } from "@/lib/boutique";
import { exigerAdministrateur } from "@/lib/compte";
import { lireDevises } from "@/lib/devises";
import { ecrireDate } from "@/lib/prix";
import { etatDe, lireVente, PAIEMENTS, type LigneVente } from "@/lib/ventes";
import { LieuAriane } from "../../entete";
import { argentDe, Exporter } from "../../inventaires/chiffres";
import { Badge, CADRE as CARTE, TEINTES } from "../../panneau";
import { ReponsePrix } from "../formulaires";

export const metadata: Metadata = { title: "Détail d'une vente" };

function Vignette({ photo, grande = false }: { photo: string | null; grande?: boolean }) {
  const taille = grande ? "size-16" : "size-10";
  return photo ? (
    // La photo passe par Next, avec les droits du compte connecté : pas d'optimisation possible.
    // eslint-disable-next-line @next/next/no-img-element
    <img src={`/photos/${photo}`} alt="" className={cn("shrink-0 rounded-lg bg-white object-contain", taille)} />
  ) : (
    <span className={cn("flex shrink-0 items-center justify-center rounded-lg bg-muted", taille)}>
      <Smartphone aria-hidden className="size-5 text-muted-foreground" />
    </span>
  );
}

const designation = ({ unite, quantite }: LigneVente) =>
  unite?.code ?? `${quantite} unité${quantite > 1 ? "s" : ""}`;

/** « ST-1021 · 128 Go » : le code et le premier trait de la description. */
const sousTitre = (ligne: LigneVente) =>
  [designation(ligne), ligne.modele.description.split(" · ")[0]].filter(Boolean).join(" · ");

const surLe = (nom: string) => `${/^[aàâeéèêiîïoôuûh]/i.test(nom) ? "l'" : "le "}${nom}`;

const ecrire = (date: string, options: Intl.DateTimeFormatOptions) =>
  new Intl.DateTimeFormat("fr-FR", { timeZone: "Europe/Paris", ...options }).format(new Date(date));

export default async function DetailVente({ params }: PageProps<"/ventes/[id]">) {
  const { client } = await exigerAdministrateur();
  const [vente, devises] = await Promise.all([lireVente(client, (await params).id), lireDevises(client)]);
  if (!vente) notFound();
  const { devise, vendue_le, point, vendeur, lignes, annulee_le, motif_annulation, paiement } = vente;
  const argent = argentDe(devises);
  const local = (montant: number) => argent(montant, devise);
  const numero = reference("V", vente.numero);
  const jour = ecrire(vendue_le, { day: "numeric", month: "long", year: "numeric" });
  const temps = ecrire(vendue_le, { hour: "2-digit", minute: "2-digit" });
  const [statut, teinte] = etatDe(vente);
  const negociees = lignes.filter((ligne) => ligne.prix_affiche !== null);
  const aRepondre = annulee_le ? [] : negociees.filter((ligne) => ligne.decision === null);
  const initiales = vendeur.nom.split(/\s+/).map((mot) => mot.charAt(0)).join("").slice(0, 2).toUpperCase();

  // Un article rendu par le client ne compte plus.
  const comptees = lignes.filter(({ retour }) => !retour);
  const somme = (valeur: (ligne: LigneVente) => number) => comptees.reduce((total, ligne) => total + valeur(ligne), 0);
  const monnaie = comptees.find(({ cout }) => cout)?.cout?.devise;
  const connus = monnaie !== undefined && comptees.every(({ cout }) => cout);
  const enReference = (montant: number) => argent(montant, monnaie!);

  return (
    <div>
      <LieuAriane nom={point.nom} />

      {aRepondre.length > 0 && (
        <div className="mb-3 flex items-center gap-3 md:hidden">
          <Link href="/ventes" aria-label="Retour aux ventes" className="-ml-1 p-1">
            <ArrowLeft aria-hidden className="size-5" />
          </Link>
          <p className="font-bold">Prix à confirmer</p>
        </div>
      )}
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="mr-auto text-2xl font-bold max-md:text-lg">Vente {numero}</h1>
        <Badge teinte={teinte}>
          <span className="max-md:hidden">{statut}</span>
          <span className="md:hidden">{aRepondre.length > 0 ? "En attente" : statut}</span>
        </Badge>
        <span className="max-md:hidden">
          <Exporter href={`/ventes/${vente.id}/export`} />
        </span>
      </div>
      <p className="text-sm text-muted-foreground md:hidden">
        {point.nom} · {temps}
      </p>
      {annulee_le && (
        <p className="mt-2 text-sm font-semibold break-words text-destructive">
          Annulée le {ecrireDate(annulee_le)} : {motif_annulation}
        </p>
      )}

      <div className="mt-4 flex flex-col gap-4">
        <section className={cn(CARTE, "order-2 p-4 md:order-1")}>
          <div className="flex flex-wrap items-center gap-3">
            <span aria-hidden className={cn("flex size-10 shrink-0 items-center justify-center rounded-full text-xs font-bold", TEINTES.orange)}>
              {initiales}
            </span>
            <div className="mr-auto min-w-0">
              <p className="font-semibold break-words">{vendeur.nom}</p>
              <p className="text-sm text-muted-foreground">
                <span className="max-md:hidden">{point.nom}</span>
                <span className="md:hidden">Vendeur · {point.nom.split(" · ").at(-1)}</span>
              </p>
            </div>
            <div className="text-right max-md:hidden">
              <p className="font-semibold">
                {jour} · {temps}
              </p>
              <p className="text-sm text-muted-foreground">{paiement ? PAIEMENTS[paiement] : "Paiement non renseigné"}</p>
            </div>
          </div>
          {negociees.map(
            ({ id, motif_prix }) =>
              motif_prix && (
                <p key={id} className="mt-3 rounded-lg bg-muted p-3 text-sm break-words md:hidden">
                  « {motif_prix} »
                </p>
              ),
          )}
        </section>

        {negociees.length > 0 && (
          <details className="order-3 text-center md:hidden">
            <summary className="cursor-pointer py-2 font-semibold text-accent-foreground">
              {lignes.length > 1 ? `Voir les ${lignes.length} articles` : "Voir l'article"}
            </summary>
            <ul className={cn(CARTE, "divide-y px-4 text-left text-sm")}>
              {lignes.map((ligne) => (
                <li key={ligne.id} className="flex justify-between gap-3 py-3">
                  <span className="min-w-0 break-words">
                    {ligne.modele.nom}
                    <span className="block text-muted-foreground">
                      {designation(ligne)}
                      {ligne.retour && ", retourné"}
                    </span>
                  </span>
                  <span className={cn("shrink-0 font-semibold", (annulee_le || ligne.retour) && "line-through")}>
                    {local(ligne.prix * ligne.quantite)}
                  </span>
                </li>
              ))}
            </ul>
          </details>
        )}

        <section className={cn(CARTE, "order-1 overflow-hidden md:order-2", negociees.length > 0 && "max-md:hidden")}>
          <h2 className="p-4 text-base font-bold">Détail de la vente</h2>
          <div className="overflow-x-auto">
            <table className="w-full min-w-160 text-sm">
              <thead className="border-y bg-muted text-left text-xs text-muted-foreground">
                <tr>
                  {["Article", "Prix affiché", "Prix payé", "Coût avec frais", "Bénéfice"].map((titre) => (
                    <th key={titre} className="px-4 py-2 font-semibold">
                      {titre}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody className="divide-y">
                {lignes.map((ligne) => {
                  const { id, modele, quantite, prix, prix_affiche, prix_catalogue, cout, retour } = ligne;
                  const hors = Boolean(annulee_le || retour);
                  return (
                    <tr key={id}>
                      <td className="px-4 py-3">
                        <div className="flex items-center gap-3">
                          <Vignette photo={modele.photo} />
                          <div>
                            <p className="font-semibold">{modele.nom}</p>
                            <p className="text-muted-foreground">{designation(ligne)}</p>
                            {retour && (
                              <Link href="/retours" className="font-semibold underline underline-offset-4">
                                Retourné par le client
                              </Link>
                            )}
                          </div>
                        </div>
                      </td>
                      <td className="px-4 py-3 whitespace-nowrap text-muted-foreground">
                        {local((prix_affiche ?? prix) * quantite)}
                        {prix_affiche === null && prix_catalogue !== null && prix_catalogue !== prix && (
                          <span className="block text-xs">Prix changé depuis : {local(prix_catalogue * quantite)}</span>
                        )}
                      </td>
                      <td className={cn("px-4 py-3 font-semibold whitespace-nowrap", hors && "line-through")}>
                        {local(prix * quantite)}
                      </td>
                      <td className="px-4 py-3 whitespace-nowrap text-muted-foreground">
                        {hors ? null : cout ? (
                          argent(cout.cout, cout.devise)
                        ) : (
                          <Link href="/devises" className="underline underline-offset-4">
                            taux à saisir
                          </Link>
                        )}
                      </td>
                      <td className={cn("px-4 py-3 font-semibold whitespace-nowrap", cout && cout.benefice < 0 && "text-destructive")}>
                        {!hors && cout && argent(cout.benefice, cout.devise)}
                      </td>
                    </tr>
                  );
                })}
                {!annulee_le && comptees.length > 0 && (
                  <tr>
                    <td className="px-4 py-3 font-semibold">Total</td>
                    <td className="px-4 py-3 whitespace-nowrap text-muted-foreground">
                      {local(somme((l) => (l.prix_affiche ?? l.prix) * l.quantite))}
                    </td>
                    <td className="px-4 py-3 font-semibold whitespace-nowrap">{local(somme((l) => l.prix * l.quantite))}</td>
                    <td className="px-4 py-3 whitespace-nowrap text-muted-foreground">
                      {connus ? enReference(somme((l) => l.cout!.cout)) : "incomplet"}
                    </td>
                    <td className="px-4 py-3 font-semibold whitespace-nowrap">
                      {connus && enReference(somme((l) => l.cout!.benefice))}
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </section>

        {negociees.map((ligne) => {
          const { id, modele, quantite, prix, motif_prix, decision, reponse } = ligne;
          const affiche = ligne.prix_affiche!;
          const ecart = (prix - affiche) * quantite;
          const signe = ecart > 0 ? "+" : "";
          return (
            <section key={id} className={cn(CARTE, "order-1 p-4 md:order-3")}>
              <div className="flex items-start justify-between gap-3 max-md:hidden">
                <h2 className="min-w-0 font-bold break-words">
                  {ecart < 0 ? "Remise" : "Supplément"} sur {surLe(modele.nom)}
                </h2>
                <span className={cn("shrink-0 rounded-lg px-3 py-1 text-sm font-semibold", TEINTES.orange)}>
                  {signe}
                  {local(ecart)}
                </span>
              </div>
              <p className="mt-1 text-sm break-words text-muted-foreground max-md:hidden">
                Motif indiqué par {vendeur.nom} · {motif_prix ?? "aucun"}
              </p>

              <div className="md:hidden">
                <div className="flex items-center gap-3">
                  <Vignette photo={modele.photo} grande />
                  <div className="min-w-0">
                    <p className="font-semibold break-words">{modele.nom}</p>
                    <p className="text-sm text-muted-foreground">{sousTitre(ligne)}</p>
                  </div>
                </div>
                <dl className="mt-2 divide-y text-sm">
                  {[
                    ["Prix affiché", local(affiche * quantite)],
                    ["Prix payé", local(prix * quantite)],
                    ["Écart", signe + local(ecart)],
                  ].map(([libelle, valeur]) => (
                    <div key={libelle} className="flex justify-between gap-3 py-2.5">
                      <dt className="text-muted-foreground">{libelle}</dt>
                      <dd className="font-bold">{valeur}</dd>
                    </div>
                  ))}
                </dl>
              </div>

              {!annulee_le && decision === null ? (
                <>
                  <p className={cn("mt-3 flex gap-2 rounded-lg p-3 text-sm", TEINTES.bleu)}>
                    <Info aria-hidden className="mt-0.5 size-4 shrink-0" />
                    <span className="max-md:hidden">
                      Une contestation signale l&apos;écart sans annuler la vente
                      {ecart < 0 && ` ni ajouter ${local(-ecart)} au solde du vendeur`}.
                    </span>
                    <span className="md:hidden">
                      La vente est déjà enregistrée. Votre décision sera conservée dans son historique.
                    </span>
                  </p>
                  <div className={cn("mt-3 bg-card", aRepondre.length === 1 && "max-md:sticky max-md:bottom-0 max-md:py-2")}>
                    <ReponsePrix ligne={id} />
                  </div>
                </>
              ) : (
                decision && (
                  <p className={cn("mt-3 flex items-center gap-2 text-sm font-semibold", decision === "conteste" && "text-destructive")}>
                    {decision === "confirme" ? <Check aria-hidden className="size-4" /> : <CircleAlert aria-hidden className="size-4" />}
                    {decision === "confirme" ? "Prix confirmé" : "Prix contesté"}
                    {reponse && ` · ${reponse}`}
                  </p>
                )
              )}
            </section>
          );
        })}
      </div>
    </div>
  );
}
