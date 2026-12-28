import { useSyncExternalStore } from "react";

const ETROIT = "(max-width: 767px)";

function suivre(prevenir: () => void) {
  const requete = window.matchMedia(ETROIT);
  requete.addEventListener("change", prevenir);
  return () => requete.removeEventListener("change", prevenir);
}

export function useIsMobile() {
  return useSyncExternalStore(
    suivre,
    () => window.matchMedia(ETROIT).matches,
    () => false,
  );
}
