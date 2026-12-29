"use client";

import { AlertDialog } from "@base-ui/react/alert-dialog";
import { Calendar, Info, Plus, ScanBarcode, Truck, X } from "lucide-react";
import { startTransition, useActionState, useRef, useState } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { ecrireEnDevise, FRAIS, totaliser, type Saisie } from "@/lib/envois";
import { ecrireTaux } from "@/lib/prix";
import { cn } from "cn";
import { Liste, Texte } from "../champs";
import { LieuAriane } from "../entete";
import { Vignette } from "../catalogue/vignette";
import { enregistrer } from "./actions";

export type ModeleEnvoi = { id: string; nom: string; description: string; photo: string | null; parUnite: boolean };
export type DeviseAchat = { code: string; libelle: string; decimales: number };

const CARTE = "rounded-xl border bg-card p-4 shadow-xs";
const CHAMP = "h-9 w-full rounded-lg border border-input bg-card px-2.5 text-base outline-none focus-visible:border-ring focus-visible:ring-3 focus-visible:ring-ring/50 md:text-sm";
const ID = "envoi";

const jour = (date: string) =>
  date ? new Intl.DateTimeFormat("fr-FR", { dateStyle: "long", timeZone: "UTC" }).format(new Date(date)) : "";

/** La planche « Préparer un envoi » : un nouvel envoi, ou un brouillon qu'on reprend. */
export function Preparation({
  id,
  saisie,
  points,
  modeles,
  devises,
  taux,
  etiquetage: initial,
  attribues,
  impression,
  scans,
  details,
  avertissement,
}: {
  id?: string;
  saisie: Saisie;
  points: { id: string; nom: string; devise: string }[];
  modeles: ModeleEnvoi[];
  devises: DeviseAchat[];
  /** Ce que vaut 1 euro dans chaque devise. */
  taux: Record<string, number>;
  etiquetage: "depart" | "reception";
  attribues: number;
  /** Les autres formats de papier. */
  impression?: React.ReactNode;
  scans?: React.ReactNode;
  details?: React.ReactNode;
  avertissement?: string;
}) {
  const [etat, action, enCours] = useActionState(enregistrer.bind(null, id ?? null), {});
  const formulaire = useRef<HTMLFormElement>(null);
  const [point, setPoint] = useState(saisie.point);
  const [date, setDate] = useState(saisie.date);
  const [lignes, setLignes] = useState(() => saisie.lignes.map((ligne, cle) => ({ ...ligne, cle })));
  const [frais, setFrais] = useState(saisie.frais);
  const [achat, setAchat] = useState(saisie.lignes[0].devise);
  const [melange, setMelange] = useState(() =>
    [...saisie.lignes, ...saisie.frais].some(({ devise }) => devise !== saisie.lignes[0].devise),
  );
  const [etiquetage, setEtiquetage] = useState(initial);
  const [scanner, setScanner] = useState(false);

  const boutique = points.find((p) => p.id === point);
  const decimales = devises.find((d) => d.code === achat)?.decimales ?? 2;
  const totaux = totaliser(
    lignes,
    frais.map(({ montant }) => montant),
  );
  const telephones = lignes.reduce(
    (total, l) => total + (modeles.find((m) => m.id === l.modele)?.parUnite ? totaux.lire(l.quantite) : 0),
    0,
  );
  const changer = (cle: number, ajout: Partial<(typeof lignes)[number]>) =>
    setLignes(lignes.map((ligne) => (ligne.cle === cle ? { ...ligne, ...ajout } : ligne)));
  const changerFrais = (nature: string, ajout: Partial<(typeof frais)[number]>) =>
    setFrais(frais.map((f) => (f.nature === nature ? { ...f, ...ajout } : f)));
  const autre = achat === "EUR" ? boutique?.devise : achat;
  const valider = () => {
    if (!formulaire.current?.reportValidity()) return;
    const champs = new FormData(formulaire.current);
    champs.set("intention", "valider");
    startTransition(() => action(champs));
  };
  const choixDevise = (nom: string, valeur: string, choisir: (code: string) => void, libelle: string) =>
    melange ? (
      <select name={nom} value={valeur} onChange={(e) => choisir(e.target.value)} aria-label={libelle} className={cn(CHAMP, "w-24")}>
        {devises.map(({ code }) => (
          <option key={code} value={code}>
            {code}
          </option>
        ))}
      </select>
    ) : (
      <input type="hidden" name={nom} value={achat} />
    );

  return (
    <>
      {boutique && <LieuAriane nom={boutique.nom} />}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-[1.625rem] leading-tight font-bold">Préparer un envoi</h1>
        <div className="flex flex-wrap gap-2">
          <Button type="submit" form={ID} variant="outline" disabled={enCours} className="h-9 px-3">
            Enregistrer le brouillon
          </Button>
          <AlertDialog.Root>
            <AlertDialog.Trigger render={<Button disabled={enCours} className="h-9 px-3" />}>
              <Truck aria-hidden />
              Valider l&apos;envoi
            </AlertDialog.Trigger>
            <AlertDialog.Portal>
              <AlertDialog.Backdrop className="fixed inset-0 z-50 bg-black/50" />
              <AlertDialog.Popup className="fixed top-1/2 left-1/2 z-50 grid w-[calc(100%-2rem)] max-w-md -translate-1/2 gap-3 rounded-lg border bg-card p-6">
                <AlertDialog.Title className="text-lg font-semibold">Valider l&apos;envoi ?</AlertDialog.Title>
                <AlertDialog.Description>
                  Le vendeur le verra en attente de réception. Les quantités ne changeront plus et les taux de change
                  seront conservés. Les coûts resteront modifiables.
                </AlertDialog.Description>
                <div className="mt-2 flex flex-wrap justify-end gap-3">
                  <AlertDialog.Close render={<Button variant="outline" className="h-9 px-4" />}>Annuler</AlertDialog.Close>
                  <AlertDialog.Close render={<Button className="h-9 px-4" />} onClick={valider}>
                    Valider l&apos;envoi
                  </AlertDialog.Close>
                </div>
              </AlertDialog.Popup>
            </AlertDialog.Portal>
          </AlertDialog.Root>
        </div>
      </div>
      <div aria-live="polite">
        {(etat.erreur || (avertissement && !etat.fait)) && (
          <p className="mt-3 text-sm font-semibold text-destructive">{etat.erreur ?? avertissement}</p>
        )}
        {etat.fait && !enCours && <p className="mt-3 text-sm font-semibold">Le brouillon est enregistré.</p>}
      </div>

      <div className="mt-4 grid items-start gap-4 xl:grid-cols-[minmax(0,1fr)_minmax(18rem,20.25rem)] xl:grid-rows-[auto_auto_1fr]">
        <form
          id={ID}
          ref={formulaire}
          // Envoi par onSubmit : avec l'attribut action, React viderait les champs après chaque refus.
          onSubmit={(evenement) => {
            evenement.preventDefault();
            const champs = new FormData(evenement.currentTarget);
            startTransition(() => action(champs));
          }}
          className="contents"
        >
          <input type="hidden" name="etiquetage" value={etiquetage} />
          <section className={cn(CARTE, "grid gap-x-3 gap-y-4 sm:grid-cols-2 xl:col-start-1")}>
            <div className="grid" onChange={(e) => setPoint((e.target as unknown as HTMLSelectElement).value)}>
              <Liste nom="point" libelle="Point de vente" choix={points.map(({ id: code, nom }) => ({ code, nom }))} valeur={saisie.point || undefined} />
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="date">Date d&apos;envoi</Label>
              <div className={cn(CHAMP, "relative flex items-center justify-between focus-within:ring-3 focus-within:ring-ring/50")}>
                <span aria-hidden>{jour(date)}</span>
                <Calendar aria-hidden className="size-4 text-muted-foreground" />
                <input
                  id="date"
                  name="date"
                  type="date"
                  value={date}
                  onChange={(e) => setDate(e.target.value)}
                  onClick={(e) => e.currentTarget.showPicker()}
                  required
                  className="absolute inset-0 size-full cursor-pointer opacity-0"
                />
              </div>
            </div>
            <Texte nom="reference" libelle="Référence" valeur={saisie.reference} required={false} maxLength={40} autoComplete="off" />
            <div className="grid content-start gap-1.5">
              <Label htmlFor="achat">Devise d&apos;achat</Label>
              <select
                id="achat"
                value={achat}
                onChange={(e) => {
                  setAchat(e.target.value);
                  setMelange(false);
                }}
                className={CHAMP}
              >
                {devises.map(({ code, libelle }) => (
                  <option key={code} value={code}>
                    {code} · {libelle}
                  </option>
                ))}
              </select>
              {!melange && (
                <button
                  type="button"
                  onClick={() => {
                    setLignes(lignes.map((l) => ({ ...l, devise: achat })));
                    setFrais(frais.map((f) => ({ ...f, devise: achat })));
                    setMelange(true);
                  }}
                  className="justify-self-start text-xs text-muted-foreground underline underline-offset-4"
                >
                  Une devise par montant
                </button>
              )}
            </div>
          </section>

          <section className="min-w-0 overflow-clip rounded-xl border bg-card shadow-xs xl:col-start-1">
            <h2 className="p-4 text-base font-bold">Articles à envoyer</h2>
            <div className="border-t text-sm">
              <div aria-hidden className={cn(COLONNES, "border-b bg-muted py-2.5 text-xs font-semibold text-muted-foreground max-sm:hidden")}>
                <span>Modèle</span>
                <span>Qté</span>
                <span>Achat unitaire</span>
                <span>Total</span>
                <span />
              </div>
              <ul className="divide-y">
                {lignes.map((ligne, rang) => {
                  const modele = modeles.find((m) => m.id === ligne.modele);
                  const devise = melange ? ligne.devise : achat;
                  const places = devises.find((d) => d.code === devise)?.decimales ?? 2;
                  return (
                    <li key={ligne.cle} className={cn(COLONNES, "items-center py-2.5 max-sm:grid-cols-[1fr_1fr_auto] max-sm:gap-y-2")}>
                      <div className="flex min-w-0 items-center gap-2.5 max-sm:col-span-full">
                        {modele ? (
                          <>
                            <Vignette photo={modele.photo} />
                            <span className="min-w-0">
                              <span className="block font-semibold break-words">{modele.nom}</span>
                              <span className="block text-xs break-words text-muted-foreground">{modele.description}</span>
                              <input type="hidden" name="modele" value={modele.id} />
                            </span>
                          </>
                        ) : (
                          <select
                            name="modele"
                            required
                            value=""
                            onChange={(e) => changer(ligne.cle, { modele: e.target.value })}
                            aria-label={`Modèle ${rang + 1}`}
                            className={CHAMP}
                          >
                            <option value="" disabled>
                              Choisir un modèle
                            </option>
                            {modeles
                              .filter((m) => !lignes.some((l) => l.modele === m.id))
                              .map((m) => (
                                <option key={m.id} value={m.id}>
                                  {m.nom}
                                </option>
                              ))}
                          </select>
                        )}
                      </div>
                      <Input
                        name="quantite"
                        value={ligne.quantite}
                        onChange={(e) => changer(ligne.cle, { quantite: e.target.value })}
                        aria-label={`Quantité, ligne ${rang + 1}`}
                        placeholder="Qté"
                        inputMode="numeric"
                        autoComplete="off"
                        maxLength={4}
                        required
                        className="h-9 px-1.5 text-base md:text-sm"
                      />
                      <div className="flex min-w-0 gap-1">
                        <Montant
                          nom="prix"
                          valeur={ligne.prix}
                          devise={devise}
                          decimales={places}
                          libelle={`Achat unitaire, ligne ${rang + 1}`}
                          court
                          required
                          onChange={(prix) => changer(ligne.cle, { prix })}
                        />
                        {choixDevise("devise", ligne.devise, (code) => changer(ligne.cle, { devise: code }), `Devise, ligne ${rang + 1}`)}
                      </div>
                      <span className="font-bold max-sm:col-span-2">
                        {ecrireEnDevise(totaux.lire(ligne.quantite) * totaux.lire(ligne.prix), devise)}
                      </span>
                      {lignes.length > 1 ? (
                        <button
                          type="button"
                          onClick={() => setLignes(lignes.filter((l) => l.cle !== ligne.cle))}
                          aria-label={`Retirer la ligne ${rang + 1}`}
                          className="flex size-7 items-center justify-center rounded-lg text-muted-foreground outline-none hover:bg-muted focus-visible:ring-3 focus-visible:ring-ring/50"
                        >
                          <X aria-hidden className="size-4" />
                        </button>
                      ) : (
                        <span />
                      )}
                    </li>
                  );
                })}
              </ul>
              <button
                type="button"
                onClick={() =>
                  setLignes([...lignes, { modele: "", quantite: "", prix: "", devise: achat, cle: Math.max(...lignes.map((l) => l.cle)) + 1 }])
                }
                className="flex items-center gap-1.5 px-4 py-3 font-semibold text-accent-foreground"
              >
                <Plus aria-hidden className="size-4" />
                Ajouter un modèle
              </button>
            </div>
          </section>

          <div className="grid content-start gap-4 xl:col-start-2 xl:row-span-3 xl:row-start-1">
            <section className={cn(CARTE, "grid grid-cols-2 gap-x-3 gap-y-4 sm:p-5")}>
              <h2 className="col-span-full text-base font-bold">Coût de l&apos;arrivage</h2>
              {FRAIS.map(({ nature, nom }, rang) => {
                const saisi = frais[rang];
                const devise = melange ? saisi.devise : achat;
                return (
                  <div key={nature} className={cn("grid min-w-0 gap-1.5", nature === "transport" && "col-span-full")}>
                    <Label htmlFor={nature}>{nom}</Label>
                    <div className="flex gap-1">
                      <Montant
                        id={nature}
                        nom={nature}
                        valeur={saisi.montant}
                        devise={devise}
                        decimales={devises.find((d) => d.code === devise)?.decimales ?? 2}
                        onChange={(montant) => changerFrais(nature, { montant })}
                      />
                      {choixDevise(`devise-${nature}`, saisi.devise, (code) => changerFrais(nature, { devise: code }), `Devise, ${nom}`)}
                    </div>
                  </div>
                );
              })}
              <dl className="col-span-full text-sm">
                {melange ? (
                  <p className="text-muted-foreground">Plusieurs devises : les totaux se calculent à l&apos;enregistrement.</p>
                ) : (
                  [
                    ["Prix d'achat", totaux.achat],
                    ["Frais d'approche", totaux.approche],
                    ["Coût total", totaux.total],
                  ].map(([nom, montant]) => (
                    <div key={nom} className="flex justify-between gap-3 border-b py-3">
                      <dt className="text-muted-foreground">{nom}</dt>
                      <dd className="font-bold">{ecrireEnDevise(Number(montant), achat, decimales)}</dd>
                    </div>
                  ))
                )}
              </dl>
              {autre && autre !== "EUR" && taux[autre] && (
                <p className="col-span-full text-xs text-muted-foreground">
                  Taux de l&apos;arrivage · 1 € = {ecrireTaux(taux[autre])} {ecrireEnDevise(0, autre, 0).slice(2)}
                </p>
              )}
              {details}
            </section>
            <p className="flex gap-2.5 rounded-xl bg-[#eaf3ff] p-3 text-sm text-[#286bce] dark:bg-[#15304f] dark:text-[#9cc3f5]">
              <Info aria-hidden className="mt-0.5 size-4 shrink-0" />
              Les frais communs sont répartis selon la valeur d&apos;achat des produits. Ces coûts sont réservés à
              l&apos;administrateur.
            </p>
          </div>
        </form>

        <div className="grid min-w-0 gap-4 xl:col-start-1">
          <section className={cn(CARTE, "grid gap-3")}>
            <div className="flex items-center justify-between gap-3">
              <h2 className="text-sm font-bold">Étiquetage des téléphones</h2>
              {scans && (
                <button
                  type="button"
                  onClick={() => setScanner(!scanner)}
                  aria-expanded={scanner}
                  aria-label="Scanner les téléphones au départ"
                  title="Scanner les téléphones au départ"
                  className="flex size-8 items-center justify-center rounded-lg outline-none hover:bg-muted focus-visible:ring-3 focus-visible:ring-ring/50"
                >
                  <ScanBarcode aria-hidden className="size-4" />
                </button>
              )}
            </div>
            <div role="group" aria-label="Moment de l'étiquetage" className="grid grid-cols-2 rounded-lg bg-muted p-0.5">
              {(
                [
                  ["depart", "Au départ"],
                  ["reception", "À la réception"],
                ] as const
              ).map(([valeur, nom]) => (
                <button
                  key={valeur}
                  type="button"
                  onClick={() => setEtiquetage(valeur)}
                  aria-pressed={etiquetage === valeur}
                  className="h-8 rounded-md text-sm font-semibold text-muted-foreground outline-none focus-visible:ring-3 focus-visible:ring-ring/50 aria-pressed:border aria-pressed:bg-card aria-pressed:text-accent-foreground"
                >
                  {nom}
                </button>
              ))}
            </div>
            <div className="flex flex-wrap items-center justify-between gap-2 text-sm">
              <p className="flex items-center gap-2">
                <span className="rounded-full bg-accent px-2.5 py-1 text-xs font-semibold text-accent-foreground">
                  {Math.min(attribues, telephones)} sur {telephones}
                </span>
                <span className="text-muted-foreground">Codes attribués</span>
              </p>
              {id ? (
                <a href={`/etiquettes/pdf?envoi=${id}&format=a4-24&type=qr`} target="_blank" className="font-semibold text-accent-foreground">
                  Imprimer les étiquettes
                </a>
              ) : (
                // Les codes s'attribuent à un envoi enregistré.
                <button type="submit" form={ID} className="font-semibold text-accent-foreground">
                  Imprimer les étiquettes
                </button>
              )}
            </div>
            {impression}
          </section>
          {scanner && scans}
        </div>
      </div>
    </>
  );
}

const COLONNES = "grid grid-cols-[minmax(0,1fr)_3.5rem_minmax(0,6.5rem)_5.5rem_1.75rem] gap-2 px-4";

/** Un montant écrit avec sa devise, « 20,00 € », et nu pendant qu'on le saisit. */
function Montant({
  nom,
  id,
  valeur,
  devise,
  decimales,
  libelle,
  court,
  required,
  onChange,
}: {
  nom: string;
  id?: string;
  valeur: string;
  devise: string;
  decimales: number;
  libelle?: string;
  /** Dans le tableau, un montant rond s'écrit sans virgule : « 555 € ». */
  court?: boolean;
  required?: boolean;
  onChange: (valeur: string) => void;
}) {
  const [saisit, setSaisit] = useState(false);
  const lu = totaliser([], []).lire(valeur);
  // Une saisie que la mise en forme changerait reste telle quelle : la base la refusera.
  const fidele = lu > 0 && Number(lu.toFixed(decimales)) === lu;
  return (
    <Input
      id={id}
      name={nom}
      value={!saisit && fidele ? ecrireEnDevise(lu, devise, court && Number.isInteger(lu) ? 0 : decimales) : valeur}
      onChange={(e) => onChange(e.target.value)}
      onFocus={() => setSaisit(true)}
      onBlur={(e) => {
        setSaisit(false);
        onChange(e.target.value.replace(/[^\d.,\s]|FCFA/g, "").trim());
      }}
      aria-label={libelle}
      inputMode="decimal"
      autoComplete="off"
      maxLength={24}
      required={required}
      className={cn("h-9 text-base md:text-sm", court && "px-1.5")}
    />
  );
}
