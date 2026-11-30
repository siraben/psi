// Assemble a Pages preview without changing the production homepage.
import { execFileSync } from 'node:child_process';
import { cp, mkdir, readFile, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { resolve } from 'node:path';

const [out, siteRef = 'origin/gh-pages'] = process.argv.slice(2);
if (!out) throw new Error('Usage: node build-preview.mjs NEW_OUTPUT_DIR [SITE_REF]');
const output = resolve(out);
const here = fileURLToPath(new URL('.', import.meta.url));
const archive = execFileSync('git', ['archive', siteRef, 'index.html', 'style.css', 'script.js', 'favicon.svg', 'assets'], {
  cwd: resolve(here, '../..'), maxBuffer: 64 * 1024 * 1024,
});
await mkdir(output);
execFileSync('tar', ['-xf', '-', '-C', output], { input: archive });
await cp(resolve(here, 'dist'), resolve(output, 'unkernel'), { recursive: true });
for (const name of ['hero-tabs.css', 'hero-tabs.mjs']) {
  await cp(resolve(here, name), resolve(output, name));
}

// The site's install tab handler activates on arrow keys. Scope it to install
// tabs so browsing the hero's tabs does not start a VM until activation.
const scriptPath = resolve(output, 'script.js');
const script = await readFile(scriptPath, 'utf8');
const tabSelector = `document.querySelectorAll('[role="tablist"]')`;
if (script.includes(tabSelector)) {
  await writeFile(scriptPath, script.replace(tabSelector, `document.querySelectorAll('.install-tabs')`));
}

const index = resolve(output, 'index.html');
const site = await readFile(index, 'utf8');
const screenshot = /^ {6}(<a class="hero-demo" [^\n]*<\/a>)$/gm;
if ([...site.matchAll(screenshot)].length !== 1) throw new Error('Expected one Haiku hero link in index.html');
await writeFile(index, site.replace('</head>', `  <meta name="robots" content="noindex">
  <link rel="stylesheet" href="hero-tabs.css">
  <script type="module" src="hero-tabs.mjs"></script>
</head>`).replace(screenshot, (_, haiku) => `      <div class="hero-showcase">
        <div class="hero-tabs" role="tablist" aria-label="Psi showcase" hidden>
          <button type="button" id="tab-hero-haiku" role="tab" aria-selected="true" aria-controls="hero-haiku">Haiku</button>
          <button type="button" id="tab-hero-unkernel" role="tab" aria-selected="false" aria-controls="hero-unkernel" tabindex="-1">Try in browser</button>
        </div>
        <div id="hero-haiku" role="tabpanel" aria-labelledby="tab-hero-haiku">${haiku}</div>
        <div id="hero-unkernel" role="tabpanel" aria-labelledby="tab-hero-unkernel" hidden>
          <iframe title="Psi live terminal (unkernel)" data-src="unkernel/?embed" allow="clipboard-read; clipboard-write"></iframe>
          <a class="hero-demo-popout" href="unkernel/" target="_blank" rel="noopener">Open terminal in a new tab ↗</a>
        </div>
      </div>`));
console.log(`Built website preview at ${output}`);
