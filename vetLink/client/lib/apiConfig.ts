const rawApiBase = import.meta.env.VITE_API_URL?.trim();
const rawBackendOrigin = import.meta.env.VITE_BACKEND_ORIGIN?.trim();
const defaultApiBase = "/api";

// Live Render backend for production deployments
const PRODUCTION_API_BASE = "https://final-vet-version2-1.onrender.com/api";

function normalizeBase(value: string) {
  return value.replace(/\/+$/, "");
}

function isBrokenProductionApi(url: string) {
  return (
    url.includes("vetlink-backend.onrender.com") ||
    url.includes("localhost") ||
    url.startsWith("/api")
  );
}

function resolveApiBase() {
  let base = defaultApiBase;

  if (rawApiBase && rawApiBase.length > 0) {
    base = normalizeBase(rawApiBase);
  } else if (rawBackendOrigin && rawBackendOrigin.length > 0) {
    base = `${normalizeBase(rawBackendOrigin)}/api`;
  }

  // Runtime fix: Vercel builds may still embed a stale/wrong VITE_API_URL
  if (typeof window !== "undefined") {
    const host = window.location.hostname;
    if (host.endsWith(".vercel.app") && isBrokenProductionApi(base)) {
      console.warn("[apiConfig] Using production API fallback:", PRODUCTION_API_BASE);
      return PRODUCTION_API_BASE;
    }
  }

  return base;
}

export const API_BASE = resolveApiBase();

export const API_ORIGIN =
  API_BASE.startsWith("http://") || API_BASE.startsWith("https://")
    ? new URL(API_BASE).origin
    : typeof window !== "undefined"
      ? window.location.origin
      : "";
