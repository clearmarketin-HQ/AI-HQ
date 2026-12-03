import { Panel } from "./Panel";
import { createClient } from "@/lib/supabase/server";
import { getOpenTasks } from "@/lib/data/tasks";
import type { OrgFilter } from "@/lib/data/org-filter";

export async function Priorities({ filter }: { filter: OrgFilter }) {
  // Session client on purpose: row-level security is the business boundary.
  const supabase = await createClient();
  const tasks = await getOpenTasks(supabase, filter);

  return (
    <Panel
      title="Priorities"
      icon={
        <svg
          viewBox="0 0 20 20"
          fill="none"
          className="h-[15px] w-[15px] flex-shrink-0 text-accent"
        >
          <path
            d="M5 3v14M5 3.8h9l-2.2 3 2.2 3H5"
            stroke="currentColor"
            strokeWidth="1.5"
            strokeLinejoin="round"
            strokeLinecap="round"
          />
        </svg>
      }
    >
      {tasks.length === 0 ? (
        <p className="text-[12.5px] text-ink-3">
          No open tasks{filter.kind === "org" ? " for this business" : ""}.
          Capture one below and it will show up here.
        </p>
      ) : (
        <div className="flex flex-col gap-2">
          {tasks.map((task, i) => (
            <div key={task.id} className="flex items-center gap-2.5">
              <span className="w-3.5 font-mono text-[11.5px] text-accent">
                {i + 1}
              </span>
              <span className="text-[12.5px]">
                {task.title}
                {filter.kind === "all" && task.orgs?.name
                  ? ` · ${task.orgs.name}`
                  : ""}
              </span>
            </div>
          ))}
        </div>
      )}
    </Panel>
  );
}
