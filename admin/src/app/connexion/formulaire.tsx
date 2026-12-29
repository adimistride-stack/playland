"use client";

import { useActionState } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { seConnecter } from "./actions";

export function Formulaire() {
  const [etat, action, enCours] = useActionState(seConnecter, {});
  return (
    <form action={action} className="grid gap-5">
      <div className="grid gap-2">
        <Label htmlFor="identifiant">E-mail</Label>
        <Input
          id="identifiant"
          name="identifiant"
          type="email"
          autoComplete="username"
          autoCapitalize="none"
          spellCheck={false}
          defaultValue={etat.identifiant}
          required
          className="h-10 md:h-9 text-base md:text-sm"
        />
      </div>
      <div className="grid gap-2">
        <Label htmlFor="mot-de-passe">Mot de passe</Label>
        <Input
          id="mot-de-passe"
          name="mot-de-passe"
          type="password"
          autoComplete="current-password"
          required
          className="h-10 md:h-9 text-base md:text-sm"
        />
      </div>
      {etat.erreur && (
        <p role="alert" className="text-sm font-semibold text-destructive">
          {etat.erreur}
        </p>
      )}
      <Button type="submit" disabled={enCours} className="h-10 md:h-9">
        {enCours ? "Connexion en cours" : "Se connecter"}
      </Button>
    </form>
  );
}
