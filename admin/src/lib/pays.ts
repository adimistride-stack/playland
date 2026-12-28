// Europe et Afrique, les deux zones du cahier des charges.
const CODES =
  "AL AD AT BE BA BG HR CY CZ DK EE FI FR DE GR HU IS IE IT LV LI LT LU MT MD MC ME NL MK NO PL PT RO SM RS SK SI ES SE CH TR UA GB " +
  "DZ AO BJ BW BF BI CV CM CF TD KM CG CD CI DJ EG GQ ER SZ ET GA GM GH GN GW KE LS LR LY MG MW ML MR MU MA MZ NA NE NG RW ST SN SC SL SO ZA SS SD TZ TG TN UG ZM ZW";

const noms = new Intl.DisplayNames("fr", { type: "region" });

export const nomDuPays = (code: string) => noms.of(code) ?? code;

export const PAYS = CODES.split(" ")
  .map((code) => ({ code, nom: nomDuPays(code) }))
  .sort((a, b) => a.nom.localeCompare(b.nom, "fr"));
