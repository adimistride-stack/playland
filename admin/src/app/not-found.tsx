import Link from "next/link";

export default function Introuvable() {
  return (
    <div className="p-4">
      <h1 className="text-2xl font-bold">Page introuvable</h1>
      <p className="mt-4">
        Cette page n&apos;existe pas ou n&apos;existe plus.{" "}
        <Link href="/" className="font-semibold underline underline-offset-4">
          Retour au tableau de bord
        </Link>
      </p>
    </div>
  );
}
