"use client";

import { usePathname, useRouter, useSearchParams } from "next/navigation";
import {
  createContext,
  useCallback,
  useContext,
  useMemo,
  type ReactNode,
} from "react";
import type { Org } from "./types";

export const ALL_ORGS_ID = "__all__";
const ALL_ORGS_OPTION: Org = { id: ALL_ORGS_ID, name: "All Businesses" };

interface OrgContextValue {
  org: Org | undefined;
  orgs: Org[];
  setOrgId: (id: string) => void;
}

const OrgContext = createContext<OrgContextValue | null>(null);

// The URL (?org=<id>) is the source of truth for the selected business, so
// server components can read it, a refresh keeps it, and a link can share it.
// This provider only drives the param. An id that is not one of the person's
// own businesses falls back to "All Businesses"; what data comes back is
// decided by row-level security either way.
export function OrgProvider({
  orgs,
  children,
}: {
  orgs: Org[];
  children: ReactNode;
}) {
  const router = useRouter();
  const pathname = usePathname();
  const searchParams = useSearchParams();
  const allOrgs = useMemo(() => [ALL_ORGS_OPTION, ...orgs], [orgs]);
  const paramId = searchParams.get("org") ?? ALL_ORGS_ID;

  const setOrgId = useCallback(
    (id: string) => {
      const next = new URLSearchParams(searchParams.toString());
      if (id === ALL_ORGS_ID) {
        next.delete("org");
      } else {
        next.set("org", id);
      }
      const qs = next.toString();
      router.push(qs ? `${pathname}?${qs}` : pathname);
    },
    [router, pathname, searchParams]
  );

  const value = useMemo<OrgContextValue>(() => {
    const org = allOrgs.find((o) => o.id === paramId) ?? allOrgs[0];
    return { org, orgs: allOrgs, setOrgId };
  }, [paramId, allOrgs, setOrgId]);

  return <OrgContext.Provider value={value}>{children}</OrgContext.Provider>;
}

export function useOrg() {
  const ctx = useContext(OrgContext);
  if (!ctx) {
    throw new Error("useOrg must be used within an OrgProvider");
  }
  return ctx;
}
