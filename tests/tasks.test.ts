import { test } from "node:test";
import assert from "node:assert/strict";
import { getOpenTasks } from "../lib/data/tasks.ts";

// A recording stand-in for the Supabase query builder. It proves WHAT is
// asked of the database; the row-level-security test proves what comes back.
function fake(result: { data: unknown; error: unknown }) {
  const calls: Array<[string, ...unknown[]]> = [];
  const q: Record<string, unknown> = {};
  for (const m of ["select", "is", "eq", "order", "limit"]) {
    q[m] = (...a: unknown[]) => {
      calls.push([m, ...a]);
      return m === "limit" ? Promise.resolve(result) : q;
    };
  }
  return { client: { from: (t: string) => (calls.push(["from", t]), q) } as never, calls };
}

const ORG = "11111111-1111-4111-8111-111111111111";

test("all businesses: open tasks only, no org filter, ranked key then score, top 4", async () => {
  const { client, calls } = fake({ data: [], error: null });
  await getOpenTasks(client, { kind: "all" });
  const names = calls.map((c) => c[0]);
  assert.ok(!names.includes("eq"), "no org filter for All Businesses");
  assert.deepEqual(calls.find((c) => c[0] === "is"), ["is", "completed_at", null]);
  assert.deepEqual(calls.filter((c) => c[0] === "order").map((c) => c[1]), ["key", "priority_score", "created_at"]);
  assert.deepEqual(calls.at(-1), ["limit", 4]);
});

test("one business: filters on that org_id", async () => {
  const { client, calls } = fake({ data: [], error: null });
  await getOpenTasks(client, { kind: "org", id: ORG });
  assert.deepEqual(calls.find((c) => c[0] === "eq"), ["eq", "org_id", ORG]);
});

test("a database error is thrown, never shown as an empty list", async () => {
  const { client } = fake({ data: null, error: new Error("boom") });
  await assert.rejects(getOpenTasks(client, { kind: "all" }), /boom/);
});

test("no rows is an empty list", async () => {
  const { client } = fake({ data: null, error: null });
  assert.deepEqual(await getOpenTasks(client, { kind: "all" }), []);
});
