// deno test supabase/functions/delete-account/
import { assertEquals } from "jsr:@std/assert@1";
import { type Deps, makeHandler, type StorageFile } from "./handler.ts";

function fake(files: StorageFile[], opts: { failRemove?: boolean; stuck?: boolean } = {}) {
  const log: string[] = [];
  let remaining = [...files];
  const deps: Deps = {
    getUser: (t) => Promise.resolve(t === "good" ? { id: "u1" } : null),
    listFiles: () => Promise.resolve(remaining.slice(0, 1000)),
    removeFiles: (bucket, names) => {
      if (opts.failRemove) return Promise.reject(new Error("storage down"));
      log.push(`remove ${bucket} ${names.length}`);
      if (!opts.stuck) remaining = remaining.filter((f) => !(f.bucket_id === bucket && names.includes(f.name)));
      return Promise.resolve();
    },
    deleteUser: (id) => { log.push(`delete ${id}`); return Promise.resolve(); },
  };
  return { deps, log };
}

const post = (token?: string) =>
  new Request("http://x/delete-account", {
    method: "POST",
    headers: token ? { Authorization: `Bearer ${token}` } : {},
  });

const photos = (n: number): StorageFile[] =>
  Array.from({ length: n }, (_, i) => ({ bucket_id: "session-photos", name: `u1/s${i}/start-back.jpg` }));

Deno.test("removes every file in batches, then deletes the user", async () => {
  const { deps, log } = fake([...photos(2500), { bucket_id: "avatars", name: "u1/avatar.jpg" }]);
  const res = await makeHandler(deps)(post("good"));
  assertEquals(res.status, 200);
  assertEquals(log.filter((l) => l.startsWith("remove session-photos")).length, 25);
  assertEquals(log.includes("remove avatars 1"), true);
  assertEquals(log.at(-1), "delete u1");
});

Deno.test("a user with no files is deleted", async () => {
  const { deps, log } = fake([]);
  assertEquals((await makeHandler(deps)(post("good"))).status, 200);
  assertEquals(log, ["delete u1"]);
});

Deno.test("no token or a bad token is 401 and deletes nothing", async () => {
  const { deps, log } = fake(photos(1));
  assertEquals((await makeHandler(deps)(post())).status, 401);
  assertEquals((await makeHandler(deps)(post("bad"))).status, 401);
  assertEquals(log, []);
});

Deno.test("only POST", async () => {
  const { deps } = fake([]);
  assertEquals((await makeHandler(deps)(new Request("http://x", { method: "GET" }))).status, 405);
});

Deno.test("if files can't be removed, the account is kept (500, retryable)", async () => {
  const { deps, log } = fake(photos(3), { failRemove: true });
  assertEquals((await makeHandler(deps)(post("good"))).status, 500);
  assertEquals(log.includes("delete u1"), false);
});

Deno.test("files that never go away don't loop forever, and the account is kept", async () => {
  const { deps, log } = fake(photos(1), { stuck: true });
  assertEquals((await makeHandler(deps)(post("good"))).status, 500);
  assertEquals(log.includes("delete u1"), false);
});
