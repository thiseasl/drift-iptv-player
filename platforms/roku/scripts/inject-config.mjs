import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const url = (process.env.DRIFT_SUPABASE_URL ?? "").trim();
const anonKey = (process.env.DRIFT_SUPABASE_ANON_KEY ?? "").trim();
const target = join(root, "data", "drift-config.json");

mkdirSync(dirname(target), { recursive: true });
writeFileSync(target, `${JSON.stringify({ url, anonKey }, null, 2)}\n`);
console.log(url && anonKey ? "Wrote Roku licensing config." : "Wrote empty Roku licensing config; Premium stays disabled until values are supplied.");
