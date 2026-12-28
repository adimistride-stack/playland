/** Affiché une seule fois : le serveur ne garde pas le mot de passe en clair. */
export function MotDePasse({ nom, valeur }: { nom: string; valeur: string }) {
  return (
    <div role="status" className="grid max-w-md gap-1 rounded-lg border p-4 text-sm">
      <p className="font-semibold">Mot de passe provisoire de {nom}</p>
      <p className="font-mono text-xl tracking-wider select-all">{valeur}</p>
      <p>
        Transmettez-le maintenant : il ne sera plus affiché. Le vendeur choisira le sien à sa prochaine connexion.
      </p>
    </div>
  );
}
