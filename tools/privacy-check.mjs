// Privacy check: stops personal data from getting into this PUBLIC repo.
// No npm needed, only Node 18+.
//
//   node tools/privacy-check.mjs --staged            what you are about to commit (pre-commit hook)
//   node tools/privacy-check.mjs --base origin/main  everything a branch changes (CI)
//   node tools/privacy-check.mjs --all               every file in the repo (a full audit)
//
// Exit code 0 = clean, 1 = something must be fixed. Rules and the reasons are in docs/PRIVACY.md.
import { execFileSync } from 'node:child_process';
import { readFileSync, existsSync } from 'node:fs';
import { extname, basename } from 'node:path';

const git = (...a) => execFileSync('git', a, { encoding: 'utf8', maxBuffer: 1 << 28 });
const args = process.argv.slice(2);
const baseIdx = args.indexOf('--base');
const mode = args.includes('--staged') ? 'staged' : args.includes('--all') ? 'all' : baseIdx >= 0 ? 'base' : null;
if (!mode) {
  console.error('Use one of: --staged | --base <ref> | --all');
  process.exit(2);
}
const base = baseIdx >= 0 ? args[baseIdx + 1] : null;

// ---------- which files to look at ----------
let files; // [{ path, status }]  status: 'A' added, 'M' modified
if (mode === 'staged') {
  files = git('diff', '--cached', '--name-status', '--diff-filter=AMR', '-z').split('\0').filter(Boolean);
} else if (mode === 'base') {
  files = git('diff', '--name-status', '--diff-filter=AMR', '-z', `${base}...HEAD`).split('\0').filter(Boolean);
} else {
  files = git('ls-files', '-z').split('\0').filter(Boolean).flatMap((p) => ['A', p]);
}
// `-z --name-status` gives pairs: status, path (renames give status, old, new: keep the new one)
const list = [];
for (let i = 0; i < files.length; ) {
  const s = files[i];
  if (s.startsWith('R')) { list.push({ status: 'A', path: files[i + 2] }); i += 3; }
  else { list.push({ status: s, path: files[i + 1] }); i += 2; }
}

// Files that may talk ABOUT these rules without being flagged by them.
const SELF = new Set(['tools/privacy-check.mjs', 'docs/PRIVACY.md']);

// An allow-list for false alarms. One entry per line: `path | reason`. The reason is mandatory.
const ALLOW = new Map();
if (existsSync('.privacy-allow')) {
  for (const l of readFileSync('.privacy-allow', 'utf8').split('\n')) {
    const t = l.trim();
    if (!t || t.startsWith('#')) continue;
    const [p, ...why] = t.split('|');
    if (why.join('|').trim().length < 5) { console.error(`.privacy-allow: "${p.trim()}" has no reason`); process.exit(1); }
    ALLOW.set(p.trim(), why.join('|').trim());
  }
}

const problems = [];
const warnings = [];
const bad = (path, msg) => problems.push(`${path}: ${msg}`);
const warn = (path, msg) => warnings.push(`${path}: ${msg}`);

// ---------- 1. file names that look like private material ----------
// Our private moodboard photos are named zntk-NN-..., osiedle-NN-... (see the private repo).
const PRIVATE_NAME = [
  /(^|[\/_-])zntk[-_]\d/i,
  /(^|[\/_-])osiedle[-_]\d/i,
  /(selfie|ekipa|kominiarka|ludzie|tabliczka-nagrobna|nagrobek|portret|portrait|face|twarz)/i,
  /(passport|paszport|dowod|id[-_]?card|prawo[-_]?jazdy|faktura|invoice|rachunek|umowa)/i,
  /\.(heic|heif|dng|raw|cr2|nef|arw|orig)$/i, // untouched camera originals
  /(^|\/)(\.env(\..*)?|.*\.(pem|p12|pfx|key)|id_rsa.*|credentials.*\.json)$/i, // secrets
];

// ---------- 2. image metadata (GPS, camera, owner, thumbnails) ----------
const IMG = new Set(['.jpg', '.jpeg', '.png', '.webp', '.gif', '.tif', '.tiff']);
function jpegMeta(d) {
  const out = [];
  let i = 2;
  while (i + 4 < d.length && d[i] === 0xff) {
    const m = d[i + 1];
    if (m === 0xda || m === 0xd9) break;
    const len = d.readUInt16BE(i + 2);
    const head = d.toString('latin1', i + 4, i + 4 + 32);
    if (m === 0xe1 && head.startsWith('Exif')) out.push('EXIF (camera, date, maybe GPS)');
    else if (m === 0xe1 && head.includes('xmp')) out.push('XMP');
    else if (m === 0xed) out.push('IPTC/Photoshop');
    else if (m === 0xfe) out.push('JPEG comment');
    else if (m === 0xe2 && head.startsWith('MPF')) out.push('multi-picture data');
    i += 2 + len;
  }
  return out;
}
function pngMeta(d) {
  const out = [];
  let i = 8;
  while (i + 8 <= d.length) {
    const len = d.readUInt32BE(i);
    const t = d.toString('latin1', i + 4, i + 8);
    if (t === 'eXIf') out.push('EXIF');
    if (t === 'tEXt' || t === 'iTXt' || t === 'zTXt') out.push(`text chunk (${d.toString('latin1', i + 8, i + 8 + 12).split('\0')[0]})`);
    if (t === 'IEND') break;
    i += 12 + len;
  }
  return out;
}
function webpMeta(d) {
  const out = [];
  let i = 12;
  while (i + 8 <= d.length) {
    const t = d.toString('latin1', i, i + 4);
    if (t === 'EXIF') out.push('EXIF');
    if (t === 'XMP ') out.push('XMP');
    i += 8 + d.readUInt32LE(i + 4) + (d.readUInt32LE(i + 4) & 1);
  }
  return out;
}
function imageSize(d, ext) {
  if (ext === '.png') return [d.readUInt32BE(16), d.readUInt32BE(20)];
  if (ext === '.jpg' || ext === '.jpeg') {
    let i = 2;
    while (i + 9 < d.length && d[i] === 0xff) {
      const m = d[i + 1];
      if (m >= 0xc0 && m <= 0xcf && m !== 0xc4 && m !== 0xc8 && m !== 0xcc) return [d.readUInt16BE(i + 7), d.readUInt16BE(i + 5)];
      i += 2 + d.readUInt16BE(i + 2);
    }
  }
  return null;
}

// ---------- 3. personal data inside text ----------
const peselOk = (s) => {
  const w = [1, 3, 7, 9, 1, 3, 7, 9, 1, 3];
  const sum = w.reduce((a, x, i) => a + x * Number(s[i]), 0);
  return (10 - (sum % 10)) % 10 === Number(s[10]);
};
const TEXT_RULES = [
  ['e-mail address', /\b[\w.+-]+@(?!users\.noreply\.github\.com|noreply\.github\.com|example\.(com|org)|anthropic\.com)[\w-]+\.[a-z]{2,}\b/gi],
  ['phone number', /(?<![\w.])(\+|00)(48|371|370|372|49|44)[\s-]?\(?\d{2,3}\)?[\s-]?\d{3}[\s-]?\d{2,4}[\s-]?\d{0,3}(?![\w])|(?<![\w.#-])\d{3}[ -]\d{3}[ -]\d{3}(?![\w-])/g],
  ['IBAN / bank account', /\b[A-Z]{2}\d{2}[ ]?(?:\d{4}[ ]?){4,7}\d{1,4}\b/g],
  ['GPS coordinates', /\b-?\d{1,2}\.\d{4,},\s*-?\d{1,3}\.\d{4,}\b/g],
  ['access token / key', /\b(ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|sk-[A-Za-z0-9_-]{30,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY-----)/g],
  ['link to a file in the private moodboard repo', /(raw\.githubusercontent\.com|github\.com)\/[\w-]+\/kolektyw-moodboard\/(raw|blob|tree|assets)\b/gi],
  ['home path / personal folder', /(?<![\w.])(\/home\/[a-z][\w.-]+|\/Users\/[A-Za-z][\w.-]+|C:\\Users\\[\w. -]{3,})/g],
];
const SKIP_TEXT = /\.(jpe?g|png|webp|gif|tiff?|ico|woff2?|ttf|mp3|ogg|wav|glb|gltf|bin|zip|pdf)$/i;

for (const { status, path } of list) {
  if (SELF.has(path) || ALLOW.has(path)) continue;
  if (!existsSync(path)) continue;

  // 1. names
  for (const re of PRIVATE_NAME) if (re.test(path)) { bad(path, `the file name looks like private material (${re}). Rename it only if it truly is safe, or add it to .privacy-allow with a reason.`); break; }

  // 2. images
  const ext = extname(path).toLowerCase();
  if (IMG.has(ext)) {
    const d = readFileSync(path);
    let meta = [];
    if (ext === '.jpg' || ext === '.jpeg') meta = jpegMeta(d);
    else if (ext === '.png') meta = pngMeta(d);
    else if (ext === '.webp') meta = webpMeta(d);
    if (meta.length) bad(path, `hidden metadata found: ${[...new Set(meta)].join(', ')}. Strip it (e.g. \`convert in.jpg -strip out.jpg\`).`);
    const size = imageSize(d, ext);
    if (size && Math.max(...size) > 2600) warn(path, `very large photo (${size.join('x')}), shrink to ~2000 px`);
    if (mode !== 'all' && status === 'A' && /^docs\/img\//.test(path) === false && /\.(jpe?g|webp|tiff?)$/i.test(path))
      warn(path, 'new photo outside docs/img/. Is it needed? Photos of real places need: no faces, no number plates, no readable signs or house numbers.');
    if (mode !== 'all' && status === 'A') {
      const reg = existsSync('docs/PRIVACY.md') ? readFileSync('docs/PRIVACY.md', 'utf8') : '';
      if (!reg.includes(path)) bad(path, 'new image is not listed in the photo register in docs/PRIVACY.md (source, licence/own photo, and that faces/plates/signs are removed).');
    }
    continue;
  }

  // 3. text
  if (SKIP_TEXT.test(path)) continue;
  let text;
  try { text = readFileSync(path, 'utf8'); } catch { continue; }
  if (text.includes('\0')) continue;
  // In diff modes only look at lines this change adds.
  if (mode !== 'all' && status === 'M') {
    const range = mode === 'staged' ? ['diff', '--cached', '-U0', '--', path] : ['diff', '-U0', `${base}...HEAD`, '--', path];
    text = git(...range).split('\n').filter((l) => l.startsWith('+') && !l.startsWith('+++')).map((l) => l.slice(1)).join('\n');
  }
  const lines = text.split('\n');
  lines.forEach((line, n) => {
    if (/privacy-ok/.test(line)) return; // one line explicitly approved: add "privacy-ok: reason" in a comment
    for (const [name, re] of TEXT_RULES) {
      re.lastIndex = 0;
      const m = re.exec(line);
      if (m) bad(`${path}${mode === 'all' || status === 'A' ? ':' + (n + 1) : ''}`, `looks like ${name}: "${m[0].slice(0, 40)}"`);
    }
    for (const m of line.matchAll(/(?<!\d)\d{11}(?!\d)/g)) if (peselOk(m[0])) bad(`${path}:${n + 1}`, 'looks like a PESEL number');
  });
}

// ---------- report ----------
for (const w of warnings) console.log(`⚠️  ${w}`);
if (problems.length) {
  console.error(`\n🛑 Privacy check failed (${problems.length}):`);
  for (const p of problems) console.error(`   - ${p}`);
  console.error('\nThis repo is PUBLIC. Fix the above, or read docs/PRIVACY.md. Nothing was changed for you.');
  process.exit(1);
}
console.log(`✅ Privacy check passed (${list.length} files, mode: ${mode}).`);
