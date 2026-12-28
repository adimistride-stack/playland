// Générateur de charge lancé par essai-charge.sh : vendeurs et administrateur simulés.
const serveur = 'http://localhost:8421';
const { ANON_KEY, SERVICE_ROLE_KEY } = process.env;
const DUREE_MS = Number(process.env.DUREE) * 1000;
const VENDEURS = 20;
const VENTES_PAR_RAFALE = 30;
const SEUILS_P95_MS = {
  connexion: 5000,
  'lecture du stock': 500,
  'lecture des ventes': 500,
  'tableau de bord': 1000,
  vente: 500,
  'temps réel': 2000,
};

const mesures = new Map();
const erreurs = new Map();
const envois = new Map();
let phase = 'préparation';

const pause = (ms) => new Promise((fin) => setTimeout(fin, ms));
const auHasard = (min, max) => min + Math.floor(Math.random() * (max - min + 1));

function ajouter(table, nom, valeur) {
  const cle = `${phase} | ${nom}`;
  if (!table.has(cle)) table.set(cle, []);
  table.get(cle).push(valeur);
}

async function appeler(chemin, { jeton = ANON_KEY, corps, methode } = {}) {
  const reponse = await fetch(serveur + chemin, {
    method: methode ?? (corps ? 'POST' : 'GET'),
    headers: {
      apikey: ANON_KEY,
      Authorization: `Bearer ${jeton}`,
      'Content-Type': 'application/json',
    },
    body: corps && JSON.stringify(corps),
    signal: AbortSignal.timeout(30_000),
  });
  const texte = await reponse.text();
  if (!reponse.ok) throw new Error(`HTTP ${reponse.status} ${texte.slice(0, 120)}`);
  return texte ? JSON.parse(texte) : null;
}

async function mesurer(nom, action) {
  const debut = performance.now();
  try {
    const resultat = await action();
    ajouter(mesures, nom, performance.now() - debut);
    return resultat;
  } catch (erreur) {
    ajouter(erreurs, nom, erreur.message);
    return null;
  }
}

async function creerCompte(numero) {
  const admin = numero === 0;
  const compte = {
    admin,
    boutique: admin ? null : numero,
    email: `compte${numero}@essai.invalid`,
    password: crypto.randomUUID(),
    recus: new Set(),
  };
  const { id } = await appeler('/auth/v1/admin/users', {
    jeton: SERVICE_ROLE_KEY,
    corps: { email: compte.email, password: compte.password, email_confirm: true },
  });
  await appeler('/rest/v1/mesure_profil', {
    jeton: SERVICE_ROLE_KEY,
    corps: { utilisateur: id, boutique: compte.boutique, role: admin ? 'admin' : 'vendeur' },
  });
  return compte;
}

function abonner(compte) {
  const table = compte.admin ? 'mesure_vente' : 'mesure_stock';
  const filtre = compte.admin ? {} : { filter: `boutique=eq.${compte.boutique}` };
  return new Promise((pret, echec) => {
    const url = `${serveur.replace('http', 'ws')}/realtime/v1/websocket?apikey=${ANON_KEY}&vsn=1.0.0`;
    const socket = new WebSocket(url);
    const envoyer = (topic, event, payload) =>
      socket.send(JSON.stringify({ topic, event, payload, ref: '1', join_ref: '1' }));
    const delai = setTimeout(() => echec(new Error('abonnement sans réponse')), 30_000);
    compte.socket = socket;
    socket.onopen = () => {
      envoyer(`realtime:${table}`, 'phx_join', {
        access_token: compte.jeton,
        config: { postgres_changes: [{ event: '*', schema: 'public', table, ...filtre }] },
      });
      compte.battement = setInterval(() => envoyer('phoenix', 'heartbeat', {}), 25_000);
    };
    socket.onmessage = ({ data }) => {
      const { event, payload } = JSON.parse(data);
      if (event === 'system' && payload.extension === 'postgres_changes') {
        clearTimeout(delai);
        if (payload.status === 'ok') pret();
        else echec(new Error(payload.message));
      } else if (event === 'postgres_changes') {
        compte.evenements = (compte.evenements ?? 0) + 1;
        const vente = envois.get(payload.data.record?.id);
        if (compte.admin && vente) {
          compte.recus.add(payload.data.record.id);
          vente.latence = performance.now() - vente.debut;
        }
      }
    };
    socket.onclose = () => {
      if (phase !== 'fin') ajouter(erreurs, 'temps réel', 'connexion fermée par le serveur');
    };
  });
}

async function vendre(compte) {
  const id = crypto.randomUUID();
  envois.set(id, { debut: performance.now(), phase });
  const recu = await mesurer('vente', () =>
    appeler('/rest/v1/rpc/mesure_vendre', {
      jeton: compte.jeton,
      corps: { p_id: id, p_produit: auHasard(1, 300), p_quantite: 1 },
    }),
  );
  if (recu === null) envois.delete(id);
}

async function travaillerVendeur(compte, fin) {
  await pause(auHasard(0, 2000));
  while (performance.now() < fin) {
    const tirage = Math.random();
    if (tirage < 0.5) {
      await mesurer('lecture du stock', () =>
        appeler('/rest/v1/mesure_stock?select=quantite,mesure_produit(id,nom,prix)&limit=100', compte),
      );
    } else if (tirage < 0.7) {
      await mesurer('lecture des ventes', () =>
        appeler('/rest/v1/mesure_vente?select=*&order=creee_le.desc&limit=50', compte),
      );
    } else {
      await vendre(compte);
    }
    await pause(auHasard(1000, 3000));
  }
}

async function travaillerAdmin(compte, fin) {
  while (performance.now() < fin) {
    await mesurer('tableau de bord', () =>
      appeler('/rest/v1/rpc/mesure_tableau_de_bord', { ...compte, corps: {} }),
    );
    await mesurer('lecture des ventes', () =>
      appeler('/rest/v1/mesure_vente?select=*&order=creee_le.desc&limit=50', compte),
    );
    await pause(3000);
  }
}

const quantile = (tries, q) => tries[Math.min(tries.length - 1, Math.ceil(tries.length * q) - 1)];

const comptes = [];
for (let numero = 0; numero <= VENDEURS; numero += 1) comptes.push(await creerCompte(numero));
const [admin, ...vendeurs] = comptes;

phase = 'arrivée';
let debut = performance.now();
await Promise.all(
  comptes.map(async (compte) => {
    const session = await mesurer('connexion', () =>
      appeler('/auth/v1/token?grant_type=password', {
        corps: { email: compte.email, password: compte.password },
      }),
    );
    if (!session) throw new Error('connexion impossible, essai interrompu');
    compte.jeton = session.access_token;
  }),
);
console.log(`21 connexions simultanées en ${((performance.now() - debut) / 1000).toFixed(1)} s`);
await Promise.all(comptes.map((compte) => mesurer('abonnement', () => abonner(compte))));

phase = 'régime';
const fin = performance.now() + DUREE_MS;
await Promise.all([travaillerAdmin(admin, fin), ...vendeurs.map((v) => travaillerVendeur(v, fin))]);
await pause(3000);

phase = 'rafale';
debut = performance.now();
await Promise.all(
  vendeurs.map(async (vendeur) => {
    for (let n = 0; n < VENTES_PAR_RAFALE; n += 1) await vendre(vendeur);
  }),
);
const dureeRafale = (performance.now() - debut) / 1000;
await pause(10_000);

for (const [id, vente] of envois) {
  phase = vente.phase;
  if (admin.recus.has(id)) ajouter(mesures, 'temps réel', vente.latence);
  else ajouter(erreurs, 'temps réel', 'vente jamais reçue par l\'administrateur');
}
phase = 'fin';
for (const compte of comptes) {
  clearInterval(compte.battement);
  compte.socket.close();
}

let conforme = true;
console.log(`Rafale : ${VENDEURS * VENTES_PAR_RAFALE} ventes en ${dureeRafale.toFixed(1)} s`);
const recusVendeurs = vendeurs.map((v) => v.evenements ?? 0);
console.log(`Changements de stock reçus par vendeur : ${Math.min(...recusVendeurs)} à ${Math.max(...recusVendeurs)}`);
console.log(`\n${'phase | opération'.padEnd(32)} nombre    p50 ms    p95 ms    max ms`);
for (const [cle, valeurs] of mesures) {
  const tries = valeurs.sort((a, b) => a - b);
  const [etape, nom] = cle.split(' | ');
  const p95 = quantile(tries, 0.95);
  // La rafale sature volontairement le serveur : seules ses erreurs comptent.
  const trop = etape !== 'rafale' && p95 > (SEUILS_P95_MS[nom] ?? Infinity);
  if (trop) conforme = false;
  const colonnes = [quantile(tries, 0.5), p95, tries.at(-1)].map((v) => v.toFixed(0).padStart(9));
  console.log(`${cle.padEnd(32)} ${String(tries.length).padStart(6)} ${colonnes.join(' ')}${trop ? '  au-dessus du seuil' : ''}`);
}
for (const [cle, liste] of erreurs) {
  conforme = false;
  console.log(`ERREUR ${cle} : ${liste.length} fois, par exemple ${liste[0]}`);
}
console.log(conforme ? '\nSeuils respectés, aucune erreur.' : '\nEssai non conforme.');
process.exit(conforme ? 0 : 1);
