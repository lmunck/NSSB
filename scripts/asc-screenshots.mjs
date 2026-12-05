#!/usr/bin/env node
//
// Replace one screenshot set on the editable App Store version with the PNGs
// in a folder.
//
//   ASC_ISSUER=<issuer-uuid> node scripts/asc-screenshots.mjs <displayType> <folder>
//   ASC_ISSUER=<issuer-uuid> node scripts/asc-screenshots.mjs --drop <displayType|previewType> ...
//
//   node scripts/asc-screenshots.mjs APP_IPHONE_67 appstore-assets/iphone-6.9
//
// Why this exists: `appstore-assets/` is ignored on purpose, because the
// submitted assets live in App Store Connect and nowhere else. That makes
// putting them there the one step of a screenshot pass that leaves no trace
// in the repository, and on 2026-12-05 it was the step that had not been
// done for two years - the 2.0 record was still carrying 2022's pictures.
//
// What it does, and all it does: finds the version that is not READY_FOR_SALE,
// finds or creates the set of that display type on its en-US localization,
// deletes what is in the set, uploads every .png in the folder in name order,
// and waits until App Store Connect says each one is COMPLETE. It never
// touches a version that is on sale, and it never submits anything.
//
// `--drop` deletes whole sets by type, screenshots or previews, for the
// display sizes Apple has stopped asking for. A set left behind keeps
// showing its old pictures on the devices it was made for.
//
// Display types that take what `scripts/seed-screenshots.py` captures:
//
//   APP_IPHONE_67           1320 x 2868   iPhone 18 Pro Max
//   APP_IPHONE_61           1206 x 2622   iPhone 18 Pro
//   APP_IPAD_PRO_3GEN_129   2064 x 2752   iPad Pro 13-inch
//   APP_WATCH_ULTRA          422 x 514    Apple Watch Ultra 4
//   APP_WATCH_SERIES_10      416 x 496    Apple Watch Series 12 (46mm)
//
// A wrong size is not refused at upload. It comes back FAILED a few seconds
// later, which is why this waits and prints the state rather than stopping
// at the last PUT. And an image with an alpha channel is refused the same
// way: `xcrun simctl io screenshot` writes one, so flatten first.
//
// Credentials are the same as `scripts/asc-record.mjs`: a key in
// ~/.appstoreconnect/private_keys, ASC_ISSUER in the environment, ASC_KEY_ID
// when there is more than one key. Read that file's header.

import crypto from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const KEY_DIR = path.join(os.homedir(), '.appstoreconnect', 'private_keys');
const ISSUER = process.env.ASC_ISSUER;
const BUNDLE = process.env.ASC_BUNDLE ?? 'com.lmunck.NSSB';
const LOCALE = process.env.ASC_LOCALE ?? 'en-US';

const args = process.argv.slice(2);
const dropping = args[0] === '--drop';
if (!ISSUER || args.length < 2) {
  console.error('usage: ASC_ISSUER=<uuid> node scripts/asc-screenshots.mjs <displayType> <folder>');
  console.error('       ASC_ISSUER=<uuid> node scripts/asc-screenshots.mjs --drop <type> [<type> ...]');
  process.exit(2);
}

const keys = fs.readdirSync(KEY_DIR).map(f => /^AuthKey_(.+)\.p8$/.exec(f)?.[1]).filter(Boolean);
const KEY_ID = process.env.ASC_KEY_ID ?? (keys.length === 1 ? keys[0] : null);
if (!KEY_ID) {
  console.error(`Several keys in ${KEY_DIR} (${keys.join(', ')}). Pick one with ASC_KEY_ID.`);
  process.exit(2);
}

const b64url = b => Buffer.from(b).toString('base64url');
function bearer() {
  const pem = fs.readFileSync(path.join(KEY_DIR, `AuthKey_${KEY_ID}.p8`), 'utf8');
  const now = Math.floor(Date.now() / 1000);
  const input = `${b64url(JSON.stringify({ alg: 'ES256', kid: KEY_ID, typ: 'JWT' }))}.`
    + b64url(JSON.stringify({ iss: ISSUER, aud: 'appstoreconnect-v1', iat: now, exp: now + 600 }));
  return `${input}.${b64url(crypto.sign('sha256', Buffer.from(input), { key: pem, dsaEncoding: 'ieee-p1363' }))}`;
}

async function api(method, p, body) {
  const res = await fetch(`https://api.appstoreconnect.apple.com${p}`, {
    method,
    headers: { Authorization: `Bearer ${bearer()}`, 'Content-Type': 'application/json' },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  const json = text ? JSON.parse(text) : {};
  if (res.status >= 300) {
    const why = json.errors?.map(e => `${e.title}: ${e.detail}`).join('; ') ?? text.slice(0, 200);
    throw new Error(`${method} ${p} -> ${res.status} ${why}`);
  }
  return json.data;
}

const app = (await api('GET', `/v1/apps?filter[bundleId]=${encodeURIComponent(BUNDLE)}&limit=1`))[0];
const versions = await api('GET', `/v1/apps/${app.id}/appStoreVersions?limit=200`);
const editable = versions.find(v => v.attributes.appStoreState !== 'READY_FOR_SALE');
if (!editable) {
  console.error('No editable version record: everything is READY_FOR_SALE. Nothing touched.');
  process.exit(1);
}
const loc = (await api('GET', `/v1/appStoreVersions/${editable.id}/appStoreVersionLocalizations?limit=50`))
  .find(l => l.attributes.locale === LOCALE);
console.log(`${app.attributes.name} ${editable.attributes.versionString} (${editable.attributes.appStoreState}), ${LOCALE}`);

const shotSets = await api('GET', `/v1/appStoreVersionLocalizations/${loc.id}/appScreenshotSets?limit=50`);

if (dropping) {
  const previewSets = await api('GET', `/v1/appStoreVersionLocalizations/${loc.id}/appPreviewSets?limit=50`);
  for (const type of args.slice(1)) {
    const shot = shotSets.find(s => s.attributes.screenshotDisplayType === type);
    const preview = previewSets.find(s => s.attributes.previewType === type);
    if (shot) { await api('DELETE', `/v1/appScreenshotSets/${shot.id}`); console.log(`  dropped screenshot set ${type}`); }
    if (preview) { await api('DELETE', `/v1/appPreviewSets/${preview.id}`); console.log(`  dropped preview set ${type}`); }
    if (!shot && !preview) console.log(`  no set of type ${type}`);
  }
  process.exit(0);
}

const [type, folder] = args;
const files = fs.readdirSync(folder).filter(f => /\.png$/i.test(f) && !/RAW/.test(f)).sort();
if (!files.length) { console.error(`No .png in ${folder}`); process.exit(2); }

let set = shotSets.find(s => s.attributes.screenshotDisplayType === type);
if (!set) {
  set = await api('POST', '/v1/appScreenshotSets', { data: {
    type: 'appScreenshotSets',
    attributes: { screenshotDisplayType: type },
    relationships: { appStoreVersionLocalization: { data: { type: 'appStoreVersionLocalizations', id: loc.id } } },
  } });
  console.log(`  created set ${type}`);
}

for (const old of await api('GET', `/v1/appScreenshotSets/${set.id}/appScreenshots?limit=50`)) {
  await api('DELETE', `/v1/appScreenshots/${old.id}`);
  console.log(`  removed ${old.attributes.fileName}`);
}

const uploaded = [];
for (const name of files) {
  const bytes = fs.readFileSync(path.join(folder, name));
  // The folder's name goes in front, so the record says which device a
  // picture is of. The file names on the record are the only place that is
  // written down - see asc-record.mjs.
  const fileName = `${path.basename(path.resolve(folder))}-${name}`;
  const shot = await api('POST', '/v1/appScreenshots', { data: {
    type: 'appScreenshots',
    attributes: { fileName, fileSize: bytes.length },
    relationships: { appScreenshotSet: { data: { type: 'appScreenshotSets', id: set.id } } },
  } });
  for (const op of shot.attributes.uploadOperations) {
    const res = await fetch(op.url, {
      method: op.method,
      headers: Object.fromEntries(op.requestHeaders.map(h => [h.name, h.value])),
      body: bytes.subarray(op.offset, op.offset + op.length),
    });
    if (res.status >= 300) throw new Error(`upload of ${name} -> ${res.status}`);
  }
  await api('PATCH', `/v1/appScreenshots/${shot.id}`, { data: {
    type: 'appScreenshots', id: shot.id,
    attributes: { uploaded: true, sourceFileChecksum: crypto.createHash('md5').update(bytes).digest('hex') },
  } });
  uploaded.push(shot.id);
  console.log(`  sent ${fileName} (${bytes.length} bytes)`);
}

// Processing is asynchronous and a refusal only shows up here.
let failed = false;
for (const id of uploaded) {
  for (let tries = 0; tries < 40; tries++) {
    const a = (await api('GET', `/v1/appScreenshots/${id}`)).attributes;
    const state = a.assetDeliveryState?.state;
    if (state === 'COMPLETE' || state === 'FAILED') {
      const why = (a.assetDeliveryState.errors ?? []).map(e => e.description ?? e.code).join('; ');
      console.log(`  ${state.padEnd(8)} ${a.fileName}${why ? `  ${why}` : ''}`);
      failed ||= state === 'FAILED';
      break;
    }
    await new Promise(r => setTimeout(r, 3000));
  }
}
process.exit(failed ? 1 : 0);
