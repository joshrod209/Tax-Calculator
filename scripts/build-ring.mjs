#!/usr/bin/env node
// Builds the web calculator into one self-contained HTML file (scripts, styles and
// fonts inlined, no network calls) and drops it on the Agentic OS ring.
//
//   npm run build:ring
//
// RING_DIR overrides the destination folder (default ~/Developer/Agentic-OS/artifacts).
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
// With output: 'export' and a custom distDir, Next writes the export into distDir itself
const out = path.join(root, '.next-ring');
const ringDir = process.env.RING_DIR || path.join(os.homedir(), 'Developer', 'Agentic-OS', 'artifacts');
const slug = 'tax-calculator';

// 1. Static export (next.config.js switches to output: 'export' under RING_EXPORT)
fs.rmSync(out, { recursive: true, force: true });
execFileSync(path.join(root, 'node_modules', '.bin', 'next'), ['build'], {
    cwd: root,
    stdio: 'inherit',
    env: { ...process.env, RING_EXPORT: '1' },
});

// 2. Inline everything into index.html
const read = (url) => fs.readFileSync(path.join(out, url.split('?')[0]));
const fontData = (url) => `data:font/woff2;base64,${read(url).toString('base64')}`;
let html = fs.readFileSync(path.join(out, 'index.html'), 'utf8');

html = html.replace(/<link rel="preload"[^>]*as="(font|script)"[^>]*\/?>/g, '');
html = html.replace(/<link rel="stylesheet" href="([^"]+)"[^>]*\/?>/g, (_, url) =>
    `<style>${read(url).toString().replace(/url\((\/_next\/static\/media\/[^)]+\.woff2)\)/g, (_m, u) => `url(${fontData(u)})`)}</style>`);
html = html.replace(/<script src="([^"]+)"([^>]*)><\/script>/g, (_, url, attrs) =>
    `<script${/nomodule/i.test(attrs) ? ' nomodule' : ''}>${read(url).toString().replace(/<\/script/gi, '<\\/script')}</script>`);
// The React Server Components payload still names the CSS file and a preloaded font.
// The CSS is inlined above, so point it at an empty stylesheet; inline the font.
html = html.replace(/\/_next\/static\/css\/[a-z0-9]+\.css/g, 'data:text/css,');
html = html.replace(/\/_next\/static\/media\/[^"\\]+\.woff2/g, (url) => fontData(url));

const leftover = html.match(/\/_next\/static\/(css|media)[^"\\]*/g);
if (leftover) throw new Error(`Still references files outside the page: ${leftover.join(', ')}`);

// 3. Drop it on the ring with its card
fs.mkdirSync(ringDir, { recursive: true });
fs.writeFileSync(path.join(ringDir, `${slug}.html`), html);
fs.writeFileSync(path.join(ringDir, `${slug}.json`), JSON.stringify({
    title: 'Tax Forecaster',
    icon: 'dash',
    kind: 'tool',
    created: new Date().toISOString(),
    note: 'Federal and California tax estimate for 2025–2027 with IRA split coaching; runs offline',
    svg: "<rect x='12' y='6' width='24' height='36' rx='3'/><rect x='16' y='10' width='16' height='8' rx='1'/><path d='M17 24H19M23 24H25M29 24H31M17 30H19M23 30H25M29 30H31M17 36H19M23 36H25M29 36H31'/>",
}, null, 2) + '\n');

fs.rmSync(out, { recursive: true, force: true });
console.log(`Ring copy: ${path.join(ringDir, `${slug}.html`)} (${Math.round(html.length / 1024)} KB)`);
