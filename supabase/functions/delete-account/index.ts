// POST /functions/v1/delete-account with the user's access token.
// 200 {deleted: true} · 401 not signed in · 500 failed (safe to retry).
//
// verify_jwt is off for this function (config.jsonc): the token is checked
// here with auth.getUser, which works with both legacy and new signing keys.

import { createClient } from "npm:@supabase/supabase-js@2";
import { makeHandler } from "./handler.ts";

const url = Deno.env.get("SUPABASE_URL")!;
const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const admin = createClient(url, serviceKey, {
  auth: { persistSession: false, autoRefreshToken: false },
});

Deno.serve(makeHandler({
  async getUser(token) {
    const { data, error } = await admin.auth.getUser(token);
    return error || !data.user ? null : { id: data.user.id };
  },

  async listFiles(token) {
    // As the user, so the function only ever sees that user's files.
    const asUser = createClient(url, anonKey, {
      global: { headers: { Authorization: `Bearer ${token}` } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data, error } = await asUser.rpc("account_storage_objects");
    if (error) throw error;
    return data ?? [];
  },

  async removeFiles(bucket, names) {
    const { error } = await admin.storage.from(bucket).remove(names);
    if (error) throw error;
  },

  async deleteUser(id) {
    const { error } = await admin.auth.admin.deleteUser(id);
    if (error) throw error;
  },
}));
