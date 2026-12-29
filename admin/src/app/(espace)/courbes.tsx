// Les courbes de la maquette, en SVG : lisses, remplies d'un dégradé, sans bibliothèque.
export const VERT = "var(--primary)";
export const BLEU = "#3b82e8";

const L = 1000;
const H = 200;

/** Un tracé lisse qui ne dépasse jamais les valeurs : les tangentes restent horizontales. */
function tracer(valeurs: number[], bas: number, haut: number) {
  const x = (i: number) => (valeurs.length > 1 ? (i / (valeurs.length - 1)) * L : 0);
  const y = (v: number) => H - ((v - bas) / (haut - bas || 1)) * H;
  const suite = valeurs.length > 1 ? valeurs : [valeurs[0] ?? 0, valeurs[0] ?? 0];
  return suite.reduce((d, v, i) => {
    if (i === 0) return `M0 ${y(v)}`;
    const [avant, ici] = valeurs.length > 1 ? [x(i - 1), x(i)] : [0, L];
    const milieu = (avant + ici) / 2;
    return `${d} C${milieu} ${y(suite[i - 1])} ${milieu} ${y(v)} ${ici} ${y(v)}`;
  }, "");
}

export function Trace({
  series,
  className,
  plafond,
  ajuste = false,
}: {
  series: { valeurs: number[]; couleur: string }[];
  className?: string;
  /** Le haut de l'échelle, quand un axe l'annonce. */
  plafond?: number;
  /** Pour les petites courbes : l'échelle part de la plus basse valeur, non de zéro. */
  ajuste?: boolean;
}) {
  const toutes = series.flatMap(({ valeurs }) => valeurs);
  const bas = ajuste ? Math.min(...toutes) * 0.95 : Math.min(0, ...toutes);
  const haut = plafond ?? Math.max(1, ...toutes);
  return (
    <svg viewBox={`0 -4 ${L} ${H + 8}`} preserveAspectRatio="none" className={className} aria-hidden>
      {series.map(({ valeurs, couleur }, rang) => {
        const trace = tracer(valeurs, bas, haut);
        const fond = `fond-${rang}-${couleur.replace(/\W/g, "")}`;
        return (
          <g key={rang}>
            <linearGradient id={fond} x1="0" y1="0" x2="0" y2="1">
              <stop offset="0" stopColor={couleur} stopOpacity="0.24" />
              <stop offset="1" stopColor={couleur} stopOpacity="0.02" />
            </linearGradient>
            <path d={`${trace} L${L} ${H} L0 ${H} Z`} fill={`url(#${fond})`} />
            <path d={trace} fill="none" stroke={couleur} strokeWidth="2" vectorEffect="non-scaling-stroke" />
          </g>
        );
      })}
    </svg>
  );
}

/** Le premier palier rond au-dessus de la plus grande valeur, en quatre graduations. */
export function graduations(sommet: number): number[] {
  const brut = Math.max(sommet, 4) / 4;
  const ordre = 10 ** Math.floor(Math.log10(brut));
  const pas = [1, 1.5, 2, 2.5, 5, 10].map((f) => f * ordre).find((p) => p >= brut)!;
  return [4, 3, 2, 1, 0].map((n) => n * pas);
}
