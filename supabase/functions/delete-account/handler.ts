// Deletes the signed-in user's account: their files first, then the auth user.
// Every table cascades from auth.users, so the database cleans up the rest
// (see supabase/tests/database/01100-account-deletion.test.sql).
//
// Files go first: if that fails, the account still exists and the user can
// retry. The other order would leave files nobody can find.

export type StorageFile = { bucket_id: string; name: string };

export interface Deps {
  /** The user the access token belongs to, or null if it's missing or invalid. */
  getUser(accessToken: string): Promise<{ id: string } | null>;
  /** The user's own files (public.account_storage_objects(), as that user). At most 1000 per call. */
  listFiles(accessToken: string): Promise<StorageFile[]>;
  /** Removes files from a bucket with the service role. */
  removeFiles(bucket: string, names: string[]): Promise<void>;
  /** Deletes the auth user with the service role. */
  deleteUser(id: string): Promise<void>;
}

const REMOVE_BATCH = 100;
// Each pass removes up to 1000 files; stop rather than loop forever if
// removal silently fails.
const MAX_PASSES = 50;

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

export function makeHandler(deps: Deps) {
  return async (req: Request): Promise<Response> => {
    if (req.method !== "POST") return json(405, { error: "method_not_allowed" });

    const token = req.headers.get("Authorization")?.match(/^Bearer\s+(.+)$/i)?.[1];
    if (!token) return json(401, { error: "not_signed_in" });

    const user = await deps.getUser(token).catch(() => null);
    if (!user) return json(401, { error: "not_signed_in" });

    try {
      for (let pass = 0; ; pass++) {
        const files = await deps.listFiles(token);
        if (files.length === 0) break;
        if (pass >= MAX_PASSES) throw new Error("files remain after repeated removal");

        const byBucket = new Map<string, string[]>();
        for (const f of files) byBucket.set(f.bucket_id, [...(byBucket.get(f.bucket_id) ?? []), f.name]);
        for (const [bucket, names] of byBucket) {
          for (let i = 0; i < names.length; i += REMOVE_BATCH) {
            await deps.removeFiles(bucket, names.slice(i, i + REMOVE_BATCH));
          }
        }
      }

      await deps.deleteUser(user.id);
    } catch (err) {
      console.error("delete-account failed", user.id, err);
      return json(500, { error: "delete_failed" });
    }

    return json(200, { deleted: true });
  };
}
