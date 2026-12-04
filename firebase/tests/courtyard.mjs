// Shared scaffolding for the rules tests.
//
// Every test file opens its own courtyard: one `RulesTestEnvironment` with a
// project id of its own, so that the files can run in parallel without one
// file's `clearFirestore()` emptying another file's collection. The ids all
// start with `demo-`, which is what makes it impossible for a mistake here to
// reach the live project: the Firebase SDKs refuse to talk to anything but an
// emulator for a `demo-` project.

import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'

import { initializeTestEnvironment } from '@firebase/rules-unit-testing'
import { setLogLevel } from 'firebase/firestore'

// Every refusal this suite asserts also makes the Firestore SDK log the
// PERMISSION_DENIED it got, at error level, which buries the test report in
// the noise of the suite working correctly. Silenced by default; set
// RULES_TEST_VERBOSE=1 to read the rule lines a refusal came from, which is
// what you want when a test fails and you need to know which clause said no.
setLogLevel(process.env.RULES_TEST_VERBOSE ? 'error' : 'silent')

const here = (name) => new URL(`../${name}`, import.meta.url)

const config = JSON.parse(readFileSync(here('firebase.json'), 'utf8'))

/// The rules under test, read from the same file the CLI deploys.
const rules = readFileSync(here('firestore.rules'), 'utf8')

/// The emulator port, read from the same place `firebase emulators:exec`
/// reads it, so there is one number to change and not two.
const port = config.emulators.firestore.port

export async function courtyard(name) {
    return initializeTestEnvironment({
        projectId: `demo-nssb-${name}`,
        firestore: { host: '127.0.0.1', port, rules }
    })
}

/// The ownerHash / askerHash / waiterHash the rules recompute for themselves:
/// sha256(uid + documentId), lowercase hex. `BreakOwner.hash` in the app.
export function hash(uid, documentId) {
    return createHash('sha256').update(uid + documentId).digest('hex')
}

export const seconds = (n) => n * 1000
export const minutes = (n) => n * 60 * 1000
export const hours = (n) => n * 60 * 60 * 1000

/// A cigarette, roughly as `CigDesign` encodes. None of the rules look at it;
/// it is here so the documents under test have the shape of real ones.
export const design = {
    title: 'Charcoal Gull',
    paperColor: 'white',
    filterColor: 'tan',
    length: 0.8
}

/// Writes a document straight into the emulator with the rules switched off.
///
/// Needed only for the states a client is not allowed to create in the first
/// place — litter that expired an hour ago, say. Everything a client *can*
/// write is written through the rules, because a setup step that bypasses
/// them is a setup step that proves nothing.
export async function plant(testEnv, path, data) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
        const { doc, setDoc } = await import('firebase/firestore')
        await setDoc(doc(context.firestore(), path), data)
    })
}
