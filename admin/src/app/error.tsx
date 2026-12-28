"use client";

export default function Echec({ retry }: { error: unknown; retry: () => void }) {
  return (
    <div role="alert">
      <p className="mb-4">Le serveur ne répond pas. Vérifiez la connexion Internet, puis réessayez.</p>
      <button
        type="button"
        onClick={() => retry()}
        className="min-h-12 rounded-lg bg-action px-6 font-semibold text-sur-action"
      >
        Réessayer
      </button>
    </div>
  );
}
