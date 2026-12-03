// The selected business reaches the server as a URL search param (?org=<id>),
// per docs/BUILD_PLAN.md decision 3. The value is INPUT, never authority:
// what a signed-in person may see is decided by row-level security through
// org_members, whatever this says.

export const ALL_ORGS = "__all__";

const UUID =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export type OrgFilter = { kind: "all" } | { kind: "org"; id: string };

export function parseOrgParam(value: string | string[] | undefined): OrgFilter {
  const raw = Array.isArray(value) ? value[0] : value;
  if (!raw || raw === ALL_ORGS || !UUID.test(raw)) {
    return { kind: "all" };
  }
  return { kind: "org", id: raw.toLowerCase() };
}
