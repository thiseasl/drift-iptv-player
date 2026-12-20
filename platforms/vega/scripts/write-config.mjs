import { writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const url = (process.env.DRIFT_SUPABASE_URL ?? "").trim() || "https://YOUR_PROJECT_REF.supabase.co";
const anonKey = (process.env.DRIFT_SUPABASE_ANON_KEY ?? "").trim() || "YOUR_SUPABASE_ANON_KEY";
const target = join(root, "src", "drift-config.ts");
writeFileSync(
  target,
  `// Public client values are injected at build time from DRIFT_SUPABASE_URL and DRIFT_SUPABASE_ANON_KEY.\n` +
    `// Never add a Supabase service-role key or Stripe secret to this file.\n` +
    `export const DRIFT_SUPABASE_URL = ${JSON.stringify(url)};\n` +
    `export const DRIFT_SUPABASE_ANON_KEY = ${JSON.stringify(anonKey)};\n`,
);
console.log(url.includes("YOUR_PROJECT_REF") ? "Vega licensing remains unconfigured." : "Wrote Vega licensing config.");
