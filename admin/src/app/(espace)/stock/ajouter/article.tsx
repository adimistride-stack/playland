"use client";

import { Plus, ScanLine, Trash2 } from "lucide-react";
import Link from "next/link";
import { useState, useTransition } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { lireMontant } from "@/lib/ajout";
import { benefice, FRAIS_SAISIS, telephoneVide, versTelephone, type Telephone } from "@/lib/article";
import { SUIVIS, type Suivi } from "@/lib/catalogue";
import { ecrireMontant } from "@/lib/prix";
import type { Devise } from "@/lib/devises";
import type { Choix } from "../../champs";
import { ChampPhoto } from "../../catalogue/photo";
import { Lecteur } from "../../envois/[id]/lecteur";
import { Panneau } from "../../panneau";
import { ajouterArticle } from "../actions";

const CHAMP = "h-10 w-full rounded-lg border border-input bg-card px-2.5 text-base md:h-9 md:text-sm";
const GROS = "h-10 px-4 md:h-9";
const DEFAUTS = ["bon", "rayé", "cassé", "remplacé"];
const BOITE = /^[A-Za-z0-9._/+-]{4,48}$/;

export type Connu = {
  id: string;
  marque: string;
  nom: string;
  suivi: Suivi;
  codes: string[];
  prix?: { montant: number; devise: string };
};

function Saisie({
  libelle,
  valeur,
  changer,
  ...options
}: { libelle: string; valeur: string; changer: (valeur: string) => void } & Omit<
  React.ComponentProps<"input">,
  "value" | "onChange"
>) {
  return (
    <label className="grid min-w-0 content-start gap-1.5 text-sm font-medium">
      {libelle}
      <Input value={valeur} onChange={(e) => changer(e.target.value)} {...options} />
    </label>
  );
}

function Selection({
  libelle,
  valeur,
  changer,
  choix,
  vide,
}: {
  libelle: string;
  valeur: string;
  changer: (valeur: string) => void;
  choix: Choix[];
  vide?: string;
}) {
  return (
    <label className="grid min-w-0 content-start gap-1.5 text-sm font-medium">
      {libelle}
      <select value={valeur} onChange={(e) => changer(e.target.value)} className={CHAMP}>
        {vide !== undefined && <option value="">{vide}</option>}
        {choix.map(({ code, nom }) => (
          <option key={code} value={code}>
            {nom}
          </option>
        ))}
      </select>
    </label>
  );
}

export function AjoutArticle({
  modeles,
  categories,
  points,
  devises,
  reference,
  taux,
  codeLu = "",
}: {
  modeles: Connu[];
  categories: Choix[];
  points: (Choix & { devise: string })[];
  devises: Devise[];
  reference: string;
  taux: Record<string, number>;
  codeLu?: string;
}) {
  const [recherche, setRecherche] = useState("");
  const [scan, setScan] = useState<"boite" | number>();
  const [marque, setMarque] = useState("");
  const [nom, setNom] = useState("");
  const [categorie, setCategorie] = useState("");
  const [suivi, setSuivi] = useState<Suivi>("unite");
  const [codes, setCodes] = useState(codeLu);
  const [description, setDescription] = useState("");
  const [photo, setPhoto] = useState<Blob>();
  const [point, setPoint] = useState(points.length === 1 ? points[0].code : "");
  const [envoyer, setEnvoyer] = useState(false);
  const [achat, setAchat] = useState(reference);
  const [choisieVente, setVente] = useState("");
  const [telephones, setTelephones] = useState<Telephone[]>([telephoneVide(0)]);
  const [quantite, setQuantite] = useState("");
  const [lot, setLot] = useState({ achat: "", vente: "" });
  const [prixSeul, setPrixSeul] = useState("");
  const [frais, setFrais] = useState<Record<string, string>>({});
  const [resultat, setResultat] = useState<{ erreur?: string; message?: string }>({});
  const [enCours, lancer] = useTransition();

  const titre = (m: Connu) => `${m.marque} ${m.nom}`;
  const connu = modeles.find((m) => titre(m).toLowerCase() === `${marque} ${nom}`.trim().toLowerCase());
  const parUnite = (connu?.suivi ?? suivi) === "unite";
  const boutique = points.find((p) => p.code === point);
  const vente = choisieVente || connu?.prix?.devise || boutique?.devise || reference;
  const choixDevises = devises.map(({ code, libelle }) => ({ code, nom: `${code} · ${libelle}` }));

  function chercher(saisie: string) {
    setRecherche(saisie);
    const lu = saisie.trim();
    const trouve = modeles.find(
      (m) => titre(m).toLowerCase() === lu.toLowerCase() || m.codes.some((c) => c.toLowerCase() === lu.toLowerCase()),
    );
    if (trouve) {
      setMarque(trouve.marque);
      setNom(trouve.nom);
      setCodes("");
      const prix = trouve.prix?.montant.toString() ?? "";
      setTelephones((avant) => avant.map((t) => ({ ...t, vente: t.vente || prix })));
      setLot((avant) => ({ ...avant, vente: avant.vente || prix }));
    } else if (/^\d{8,14}$/.test(lu)) {
      setCodes(lu);
    }
  }

  const changer = (cle: number, champ: keyof Telephone, valeur: string) =>
    setTelephones((avant) => avant.map((t) => (t.cle === cle ? { ...t, [champ]: valeur } : t)));

  const nombre = Number(quantite);
  const sommes = {
    frais: FRAIS_SAISIS.reduce((total, f) => total + (lireMontant(frais[f.nature] ?? "") ?? 0), 0),
    valeur: parUnite
      ? telephones.reduce((total, t) => total + (lireMontant(t.achat) ?? 0), 0)
      : (lireMontant(lot.achat) ?? 0) * (nombre || 0),
  };
  const gain = (prix: { achat: string; vente: string }) => {
    const calcul = benefice(
      { achat: lireMontant(prix.achat), vente: lireMontant(prix.vente) },
      sommes,
      { achat, vente },
      taux,
    );
    return (
      calcul && (
        <p className={`text-sm font-semibold ${calcul.gain < 0 ? "text-destructive" : "text-accent-foreground"}`}>
          Coût de revient {ecrireMontant(calcul.revient, achat, devises)}, bénéfice{" "}
          {ecrireMontant(calcul.gain, achat, devises)} par pièce ({calcul.pourcent} %)
        </p>
      )
    );
  };

  const stock = parUnite ? telephones.length : nombre > 0 ? nombre : 0;

  function enregistrer(evenement: React.FormEvent) {
    evenement.preventDefault();
    if (stock > 0 && !point) return setResultat({ erreur: "Choisissez la boutique." });
    const lignes = !stock
      ? []
      : parUnite
        ? telephones.map((t) => versTelephone(t, { achat, vente }))
        : [
            {
              quantite: nombre,
              prix_achat: lireMontant(lot.achat),
              prix_vente: lireMontant(lot.vente),
              devise: achat,
              devise_vente: vente,
            },
          ];
    const formulaire = new FormData();
    formulaire.set(
      "article",
      JSON.stringify({
        marque,
        nom,
        point,
        envoyer,
        lignes,
        frais: FRAIS_SAISIS.flatMap(({ nature }) => {
          const montant = lireMontant(frais[nature] ?? "");
          return montant && lignes.length ? [{ nature, montant, devise: achat }] : [];
        }),
        prix: { montant: prixSeul, devise: vente },
      }),
    );
    for (const [champ, valeur] of Object.entries({ marque, nom, categorie, suivi, codes, description })) {
      formulaire.set(champ, valeur.trim());
    }
    if (photo) formulaire.set("photo", photo);
    lancer(async () => {
      const reponse = await ajouterArticle(formulaire);
      if (reponse.erreur) return setResultat({ erreur: reponse.erreur });
      setResultat({
        message: !reponse.ajoutes
          ? `${marque} ${nom} est enregistré au catalogue.`
          : envoyer
            ? `${reponse.ajoutes} article(s) mis en envoi. Imprimez les étiquettes, le vendeur les scanne à l'arrivée.`
            : `${reponse.ajoutes} article(s) ajouté(s) au stock.`,
      });
      // La boutique et l'article restent : on en saisit souvent plusieurs à la suite.
      setTelephones([telephoneVide(Date.now(), "", connu?.prix?.montant.toString() ?? "")]);
      setQuantite("");
      setFrais({});
    });
  }

  return (
    <form onSubmit={enregistrer} className="grid gap-4">
      <Panneau titre="1. L'article">
        <div className="grid gap-3">
          <div className="flex flex-wrap items-end gap-3">
            <Button type="button" variant="outline" className={GROS} onClick={() => setScan(scan ? undefined : "boite")}>
              <ScanLine aria-hidden className="size-4" />
              {scan === "boite" ? "Fermer la caméra" : "Scanner le code-barres"}
            </Button>
            <div className="min-w-64 flex-1">
              <Saisie
                libelle="Code-barres ou article déjà au catalogue"
                valeur={recherche}
                changer={chercher}
                list="connus"
                autoComplete="off"
                // Une douchette termine par Entrée : cela ne doit pas enregistrer.
                onKeyDown={(e) => e.key === "Enter" && e.preventDefault()}
              />
              <datalist id="connus">
                {modeles.map((m) => (
                  <option key={m.id} value={titre(m)} />
                ))}
              </datalist>
            </div>
          </div>
          {scan === "boite" && (
            <Lecteur
              attendu={BOITE}
              formats={["EAN13", "EAN8", "UPCA", "Code128", "QRCode"]}
              consigne="Placez le code-barres de la boîte devant la caméra."
              onCode={(code) => {
                chercher(code);
                setScan(undefined);
              }}
            />
          )}
          <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
            <Saisie libelle="Marque" valeur={marque} changer={setMarque} maxLength={80} required />
            <Saisie libelle="Nom du modèle" valeur={nom} changer={setNom} maxLength={120} required />
            {!connu && (
              <>
                <Selection libelle="Catégorie" valeur={categorie} changer={setCategorie} choix={categories} vide="Choisir" />
                <Selection
                  libelle="Type de suivi"
                  valeur={suivi}
                  changer={(v) => setSuivi(v as Suivi)}
                  choix={SUIVIS.map(({ code, nom }) => ({ code, nom }))}
                />
                <Saisie libelle="Code-barres de la boîte (facultatif)" valeur={codes} changer={setCodes} />
                <Saisie libelle="Description (facultative)" valeur={description} changer={setDescription} maxLength={500} />
                <div className="sm:col-span-2">
                  <ChampPhoto actuelle={null} onPhoto={setPhoto} />
                </div>
              </>
            )}
          </div>
          {connu && (
            <p className="text-sm text-muted-foreground">
              Article déjà au catalogue, {parUnite ? "suivi appareil par appareil" : "compté en quantité"}.{" "}
              <Link href={`/catalogue?modele=${connu.id}`} className="underline underline-offset-4">
                Voir sa fiche
              </Link>
            </p>
          )}
        </div>
      </Panneau>

      <Panneau titre="2. Le stock et les prix">
        <div className="grid gap-4">
          <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
            <Selection
              libelle="Où"
              valeur={envoyer ? "envoi" : "boutique"}
              changer={(v) => setEnvoyer(v === "envoi")}
              choix={[
                { code: "boutique", nom: "Déjà en boutique" },
                { code: "envoi", nom: "À envoyer (scanné à l'arrivée)" },
              ]}
            />
            <Selection libelle="Boutique" valeur={point} changer={setPoint} choix={points} vide="Choisir" />
            <Selection libelle="Devise d'achat" valeur={achat} changer={setAchat} choix={choixDevises} />
            <Selection libelle="Devise de vente" valeur={vente} changer={setVente} choix={choixDevises} />
          </div>

          {parUnite ? (
            <>
              {telephones.map((t, rang) => (
                <fieldset key={t.cle} className="grid gap-3 rounded-lg border p-3 sm:grid-cols-2 xl:grid-cols-4">
                  <legend className="px-1 text-sm font-bold">
                    Appareil {rang + 1} sur {telephones.length}
                  </legend>
                  <div className="flex items-end gap-2">
                    <div className="min-w-0 flex-1">
                      <Saisie
                        libelle="IMEI (facultatif)"
                        valeur={t.imei}
                        changer={(v) => changer(t.cle, "imei", v)}
                        inputMode="numeric"
                        pattern="\d{15}"
                        maxLength={15}
                      />
                    </div>
                    <Button
                      type="button"
                      variant="outline"
                      className={GROS}
                      aria-label="Scanner l'IMEI"
                      onClick={() => setScan(scan === t.cle ? undefined : t.cle)}
                    >
                      <ScanLine aria-hidden className="size-4" />
                    </Button>
                  </div>
                  <Saisie libelle="Batterie %" valeur={t.batterie} changer={(v) => changer(t.cle, "batterie", v)} type="number" min={0} max={100} />
                  <Selection libelle="Écran" valeur={t.ecran} changer={(v) => changer(t.cle, "ecran", v)} choix={DEFAUTS.map((d) => ({ code: d, nom: d }))} vide="Non noté" />
                  <Selection libelle="Coque" valeur={t.coque} changer={(v) => changer(t.cle, "coque", v)} choix={DEFAUTS.map((d) => ({ code: d, nom: d }))} vide="Non noté" />
                  {scan === t.cle && (
                    <div className="col-span-full">
                      <Lecteur
                        attendu={/^\d{15}$/}
                        consigne="Visez le code-barres IMEI de la boîte."
                        onCode={(code) => {
                          changer(t.cle, "imei", code);
                          setScan(undefined);
                        }}
                      />
                    </div>
                  )}
                  <Saisie libelle="Autre état" valeur={t.etat} changer={(v) => changer(t.cle, "etat", v)} />
                  <Saisie libelle="Remarque (cachée aux vendeurs)" valeur={t.remarque} changer={(v) => changer(t.cle, "remarque", v)} maxLength={500} />
                  <Saisie libelle={`Prix d'achat (${achat})`} valeur={t.achat} changer={(v) => changer(t.cle, "achat", v)} inputMode="decimal" />
                  <Saisie libelle={`Prix de vente (${vente})`} valeur={t.vente} changer={(v) => changer(t.cle, "vente", v)} inputMode="decimal" />
                  <div className="col-span-full flex flex-wrap items-center justify-between gap-2">
                    <div>{gain(t)}</div>
                    <Button
                      type="button"
                      variant="ghost"
                      className={GROS}
                      onClick={() => setTelephones((avant) => avant.filter((x) => x.cle !== t.cle))}
                    >
                      <Trash2 aria-hidden className="size-4" />
                      Retirer
                    </Button>
                  </div>
                </fieldset>
              ))}
              <Button
                type="button"
                variant="outline"
                className={`${GROS} justify-self-start`}
                onClick={() =>
                  setTelephones((avant) => [
                    ...avant,
                    telephoneVide(Date.now(), avant.at(-1)?.achat, avant.at(-1)?.vente ?? connu?.prix?.montant.toString()),
                  ])
                }
              >
                <Plus aria-hidden className="size-4" />
                Ajouter un appareil du même modèle
              </Button>
            </>
          ) : (
            <div className="grid gap-3 sm:grid-cols-3">
              <Saisie libelle="Quantité" valeur={quantite} changer={setQuantite} type="number" min={0} max={99999} />
              <Saisie libelle={`Prix d'achat unitaire (${achat})`} valeur={lot.achat} changer={(v) => setLot({ ...lot, achat: v })} inputMode="decimal" />
              <Saisie libelle={`Prix de vente (${vente})`} valeur={lot.vente} changer={(v) => setLot({ ...lot, vente: v })} inputMode="decimal" />
              <div className="col-span-full">{gain(lot)}</div>
            </div>
          )}

          {stock === 0 ? (
            <div className="grid gap-3 sm:grid-cols-3">
              <p className="col-span-full text-sm text-muted-foreground">
                Sans stock à ajouter, seul l&apos;article est enregistré au catalogue.
              </p>
              <Saisie libelle={`Prix de vente du modèle (${vente})`} valeur={prixSeul} changer={setPrixSeul} inputMode="decimal" />
            </div>
          ) : (
            <div className="grid gap-3 sm:grid-cols-3">
              {FRAIS_SAISIS.map(({ nature, nom }) => (
                <Saisie
                  key={nature}
                  libelle={`${nom} (${achat}, pour le tout)`}
                  valeur={frais[nature] ?? ""}
                  changer={(v) => setFrais((avant) => ({ ...avant, [nature]: v }))}
                  inputMode="decimal"
                />
              ))}
            </div>
          )}
          <Label className="text-sm font-normal text-muted-foreground">
            Le vendeur ne voit que le prix de vente.
          </Label>
        </div>
      </Panneau>

      <div className="flex flex-wrap items-center gap-3">
        <Button type="submit" disabled={enCours} className={GROS}>
          {enCours ? "Enregistrement en cours" : "Enregistrer l'article"}
        </Button>
        <p role="status" className={resultat.erreur ? "font-semibold text-destructive" : "font-semibold"}>
          {resultat.erreur ?? resultat.message}{" "}
          {resultat.message && (
            <Link href={envoyer ? "/envois" : "/stock"} className="underline underline-offset-4">
              {envoyer ? "Voir les envois" : "Voir le stock"}
            </Link>
          )}
        </p>
      </div>
    </form>
  );
}
