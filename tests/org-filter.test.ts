import { test } from "node:test";
import assert from "node:assert/strict";
import { parseOrgParam } from "../lib/data/org-filter.ts";

const A = "11111111-1111-4111-8111-111111111111";

test("no param, __all__, and junk all mean every business the person can see", () => {
  for (const v of [undefined, "", "__all__", "not-a-uuid", "1; drop table tasks", "' or 1=1 --"]) {
    assert.deepEqual(parseOrgParam(v), { kind: "all" });
  }
});

test("a real business id narrows to that business, case-normalised", () => {
  assert.deepEqual(parseOrgParam(A), { kind: "org", id: A });
  assert.deepEqual(parseOrgParam(A.toUpperCase()), { kind: "org", id: A });
});

test("a repeated param uses the first value only", () => {
  assert.deepEqual(parseOrgParam([A, "22222222-2222-4222-8222-222222222222"]), { kind: "org", id: A });
});
