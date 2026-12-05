#!/usr/bin/env node
//
// Read an app's App Store Connect record and print it.
//
//   ASC_ISSUER=<issuer-uuid> node scripts/asc-record.mjs
//
// Why this exists: `docs/APP_STORE_2_0.md` describes a version record that
// nothing in this repository can see. Prose goes stale silently — on
// 2026-12-05 it had the screenshot dates wrong and the order of two events
// backwards, and both were one query away. Re-run this instead of trusting
// the document, and correct the document when they disagree.
//
// The live App Store is NOT a substitute. An unreleased version record is
// invisible there, and the public lookup API also omits the subtitle and
// serves only the legacy screenshot sets, which is how both of those errors
// got in.
//
// Credentials. Needs an App Store Connect API key (`.p8`) in
// ~/.appstoreconnect/private_keys, plus the team's issuer ID, which is NOT
// stored here and is not in the key file: read it from App Store Connect
// under Users and Access -> Integrations -> App Store Connect API, and pass
// it in the environment. The key is read from disk and never printed.
//
//   ASC_ISSUER   required, the issuer UUID
//   ASC_KEY_ID   optional, the key's 10-character id; defaults to the only
//                key present, and is only needed when there is more than one
//   ASC_BUNDLE   optional, defaults to com.lmunck.NSSB
//
// Needs nothing installed: ES256 is signed with node:crypto.

import crypto from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const KEY_DIR = path.join(os.homedir(), '.appstoreconnect', 'private_keys');
const ISSUER = process.env.ASC_ISSUER;
const BUNDLE = process.env.ASC_BUNDLE ?? 'com.lmunck.NSSB';

if (!ISSUER) {
  console.error('ASC_ISSUER is not set. See the header of this file for where to find it.');
  process.exit(2);
}

function keyId() {
  if (process.env.ASC_KEY_ID) return process.env.ASC_KEY_ID;
  let found;
  try {
    found = fs.readdirSync(KEY_DIR).map(f => /^AuthKey_(.+)\.p8$/.exec(f)?.[1]).filter(Boolean);
  } catch {
    console.error(`No ${KEY_DIR}. Put an App Store Connect API key there.`);
    process.exit(2);
  }
  if (found.length === 1) return found[0];
  console.error(found.length
    ? `Several keys in ${KEY_DIR} (${found.join(', ')}). Pick one with ASC_KEY_ID.`
    : `No AuthKey_*.p8 in ${KEY_DIR}.`);
  process.exit(2);
}

const KEY_ID = keyId();
const b64url = b => Buffer.from(b).toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');

function bearer() {
  const pem = fs.readFileSync(path.join(KEY_DIR, `AuthKey_${KEY_ID}.p8`), 'utf8');
  const now = Math.floor(Date.now() / 1000);
  const input = `${b64url(JSON.stringify({ alg: 'ES256', kid: KEY_ID, typ: 'JWT' }))}.`
    + b64url(JSON.stringify({ iss: ISSUER, aud: 'appstoreconnect-v1', iat: now, exp: now + 600 }));
  // ECDSA JWTs need the raw r||s pair, not node's default DER.
  const sig = crypto.sign('sha256', Buffer.from(input), { key: pem, dsaEncoding: 'ieee-p1363' });
  return `${input}.${b64url(sig)}`;
}

async function get(pathOrUrl) {
  const url = pathOrUrl.startsWith('http') ? pathOrUrl : `https://api.appstoreconnect.apple.com${pathOrUrl}`;
  const res = await fetch(url, { headers: { Authorization: `Bearer ${bearer()}` } });
  const text = await res.text();
  let body;
  try { body = JSON.parse(text); } catch { body = text; }
  if (res.status !== 200) {
    const why = body?.errors?.map(e => `${e.title}: ${e.detail}`).join('; ') ?? String(body).slice(0, 200);
    return { status: res.status, why, data: null };
  }
  return { status: 200, data: body.data, body };
}

// `fields[...]` on appStoreVersions is rejected outright by the API, which
// answers 200 with no `data` rather than an error. Ask for whole objects.
const apps = await get(`/v1/apps?filter[bundleId]=${encodeURIComponent(BUNDLE)}&limit=1`);
if (!apps.data?.length) {
  console.error(`Could not read ${BUNDLE}: ${apps.why ?? 'no such app on this account'}`);
  process.exit(1);
}
const app = apps.data[0];
console.log(`${app.attributes.name}  ${BUNDLE}  id=${app.id}  (key ${KEY_ID})\n`);

const versions = (await get(`/v1/apps/${app.id}/appStoreVersions?limit=200`)).data ?? [];
console.log('VERSION RECORDS');
for (const v of versions) {
  const a = v.attributes;
  console.log(`  ${a.versionString.padEnd(5)} ${a.platform.padEnd(8)} ${String(a.appStoreState).padEnd(23)} created ${String(a.createdDate).slice(0, 10)}`);
}

const builds = (await get(`/v1/builds?filter[app]=${app.id}&limit=20&sort=-uploadedDate`)).data ?? [];
console.log('\nBUILDS, newest first');
for (const b of builds.slice(0, 6)) {
  const a = b.attributes;
  console.log(`  (${String(a.version).padEnd(3)}) ${String(a.processingState).padEnd(9)} minOs ${String(a.minOsVersion).padEnd(5)} uploaded ${String(a.uploadedDate).slice(0, 19)} expired=${a.expired}`);
}

// The newest editable version is the one worth reporting on in detail.
const editable = versions.find(v => v.attributes.appStoreState !== 'READY_FOR_SALE');
if (!editable) {
  console.log('\nNo editable version record: everything is READY_FOR_SALE.');
  process.exit(0);
}
const id = editable.id;
console.log(`\n--- ${editable.attributes.versionString} (${editable.attributes.appStoreState}) ---`);

const build = await get(`/v1/appStoreVersions/${id}/build`);
console.log(`\nBUILD ATTACHED: ${build.data ? `(${build.data.attributes.version}) ${build.data.attributes.processingState}` : 'none'}`);

const submission = await get(`/v1/appStoreVersions/${id}/appStoreVersionSubmission`);
console.log(`SUBMITTED FOR REVIEW: ${submission.status === 200 && submission.data ? 'yes' : 'no'}`);

const review = await get(`/v1/appStoreVersions/${id}/appStoreReviewDetail`);
if (review.data) {
  const a = review.data.attributes;
  const contact = ['contactFirstName', 'contactLastName', 'contactPhone', 'contactEmail'];
  // All-null here IS a submission blocker. This comment used to say the
  // opposite - that 1.0, 1.2 and 1.3 "all shipped with exactly this", so the
  // contact must be inherited from the account. Why the shipped versions
  // read as null is not known; what is known is that it proves nothing
  // about a new one. Adding 2.0 to a draft submission on 2026-12-05 was
  // refused for all four fields by name, and the notes cannot be saved
  // without them either.
  const missing = contact.filter(f => a[f] === null);
  console.log(`REVIEW CONTACT: ${missing.length ? `MISSING ${missing.join(', ')} - required before submitting` : 'set on this version'}`);
  console.log(`REVIEW NOTES: ${a.notes ? `${a.notes.length} chars` : 'none'}`);
}

for (const loc of (await get(`/v1/appStoreVersions/${id}/appStoreVersionLocalizations?limit=50`)).data ?? []) {
  const a = loc.attributes;
  console.log(`\nCOPY (${a.locale}, appStoreVersionLocalizations/${loc.id.slice(0, 8)})`);
  for (const f of ['description', 'keywords', 'promotionalText', 'whatsNew']) {
    console.log(`  ${f.padEnd(16)} ${a[f] == null ? '(empty)' : `${String(a[f]).length} chars`}`);
  }

  console.log('\nSCREENSHOTS');
  for (const set of (await get(`/v1/appStoreVersionLocalizations/${loc.id}/appScreenshotSets?limit=50`)).data ?? []) {
    const shots = (await get(`/v1/appScreenshotSets/${set.id}/appScreenshots?limit=50`)).data ?? [];
    console.log(`  ${set.attributes.screenshotDisplayType.padEnd(22)} ${String(shots.length).padStart(2)} images`);
    // The file names are the only record of when a shot was taken. Read them.
    for (const s of shots) console.log(`     ${s.attributes.fileName}`);
  }

  console.log('\nAPP PREVIEWS');
  const sets = (await get(`/v1/appStoreVersionLocalizations/${loc.id}/appPreviewSets?limit=50`)).data ?? [];
  if (!sets.length) console.log('  none');
  for (const set of sets) {
    const previews = (await get(`/v1/appPreviewSets/${set.id}/appPreviews?limit=50`)).data ?? [];
    console.log(`  ${String(set.attributes.previewType).padEnd(22)} ${previews.length} video(s)`);
  }
}

// The subtitle and the name live on appInfo, not on the version, so a version
// record alone cannot tell you what the product page will say.
console.log('\nAPP INFO (where the name and subtitle live)');
for (const info of (await get(`/v1/apps/${app.id}/appInfos?limit=10`)).data ?? []) {
  for (const loc of (await get(`/v1/appInfos/${info.id}/appInfoLocalizations?limit=50`)).data ?? []) {
    const a = loc.attributes;
    console.log(`  ${String(info.attributes.appStoreState).padEnd(23)} ${a.locale}  name=${JSON.stringify(a.name)}  subtitle=${JSON.stringify(a.subtitle)}`);
  }
}
