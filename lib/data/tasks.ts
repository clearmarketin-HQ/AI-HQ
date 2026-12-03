import type { SupabaseClient } from "@supabase/supabase-js";
import type { OrgFilter } from "./org-filter.ts";

export interface PriorityTask {
  id: string;
  org_id: string;
  title: string;
  urgency: string;
  key: boolean;
  priority_score: number;
  due_date: string | null;
  orgs: { name: string } | null;
}

const COLUMNS =
  "id, org_id, title, urgency, key, priority_score, due_date, orgs(name)";

/**
 * Open tasks, most important first. `client` MUST be the signed-in user's
 * session client (anon key + cookies), never the service-role client: the
 * tasks_org policy then returns only businesses the person belongs to, no
 * matter what `filter` asks for. "all" means no org filter (everything the
 * person can see); a real id narrows to that business.
 */
export async function getOpenTasks(
  client: Pick<SupabaseClient, "from">,
  filter: OrgFilter,
  limit = 4
): Promise<PriorityTask[]> {
  let query = client.from("tasks").select(COLUMNS).is("completed_at", null);

  if (filter.kind === "org") {
    query = query.eq("org_id", filter.id);
  }

  const { data, error } = await query
    .order("key", { ascending: false })
    .order("priority_score", { ascending: false })
    .order("created_at", { ascending: false })
    .limit(limit);

  if (error) {
    throw error;
  }

  return (data ?? []) as unknown as PriorityTask[];
}
