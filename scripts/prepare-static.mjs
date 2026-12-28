import { cpSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { build } from 'esbuild';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const output = resolve(root, process.env.OUTPUT_DIR || 'public');
const url = process.env.SUPABASE_URL || process.env.NEXT_PUBLIC_SUPABASE_URL;
const publishableKey = process.env.SUPABASE_PUBLISHABLE_KEY || process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;

if (!url || !publishableKey) {
  throw new Error('SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY are required');
}
if (!url.startsWith('https://')) {
  throw new Error('SUPABASE_URL must use HTTPS');
}

const files = [
  'index.html',
  'manifest.json',
  'icon.svg',
  'icon-maskable.svg',
  'sw.js',
  'supabase-app.js'
];

rmSync(output, { recursive: true, force: true });
mkdirSync(output, { recursive: true });
for (const file of files) {
  cpSync(resolve(root, file), resolve(output, file));
}
cpSync(resolve(root, 'vendor'), resolve(output, 'vendor'), { recursive: true });
writeFileSync(
  resolve(output, 'supabase-config.js'),
  `window.SUPABASE_CONFIG = {\n  url: ${JSON.stringify(url)},\n  publishableKey: ${JSON.stringify(publishableKey)}\n};\n`
);
await build({
  entryPoints: [resolve(root, 'mobile/native-bridge.js')],
  bundle: true,
  format: 'iife',
  platform: 'browser',
  target: ['chrome60'],
  minify: true,
  legalComments: 'none',
  outfile: resolve(output, 'native-bridge.js')
});
console.log(`Static site and native bridge prepared in ${output}`);
