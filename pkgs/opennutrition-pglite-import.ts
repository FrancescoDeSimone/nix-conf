// One-time import from a pg_dump --data-only --inserts file into the embedded
// PGlite database. Migrations run first, so the schema is the current one.
//
//   opennutrition-pglite-import <pglite-dir> <dump.sql>
//
// The dump is produced with:
//   pg_dump "$DATABASE_URL" --data-only --inserts --no-owner --no-privileges \
//     --exclude-table-data=drizzle.__drizzle_migrations > dump.sql
import { readFileSync } from "node:fs";
import { PGlite } from "@electric-sql/pglite";
import { pg_trgm } from "@electric-sql/pglite/contrib/pg_trgm";
import { createDb } from "../src/db";

const [dir, dump] = process.argv.slice(2);
if (!dir || !dump) {
  console.error("usage: opennutrition-pglite-import <pglite-dir> <dump.sql>");
  process.exit(2);
}

const migrated = await createDb(`pglite:${dir}`, {migrate: true});
await migrated.close();

const sql = readFileSync(dump, "utf8")
  .split("\n")
  .filter((line) => !line.startsWith("\\"))
  .join("\n");

const db = new PGlite({dataDir: dir, extensions: {pg_trgm}});
await db.waitReady;
try {
  await db.exec(sql);
} finally {
  await db.close();
}
