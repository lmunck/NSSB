// The catch-all. Three collections exist; everything else is denied, for
// everybody, signed in or not.
//
// /stats is called out by name because the proposal wanted it and the rules
// have a comment explaining why it was never written. If a scheduled function
// ever starts writing one, this test is where that shows up.

import { after, before, beforeEach, describe, it } from 'node:test'

import { assertFails } from '@firebase/rules-unit-testing'
import { deleteDoc, doc, getDoc, setDoc } from 'firebase/firestore'

import { courtyard } from './courtyard.mjs'

let testEnv

before(async () => { testEnv = await courtyard('nothing-else') })
after(async () => { await testEnv.cleanup() })
beforeEach(async () => { await testEnv.clearFirestore() })

const signedIn = () => testEnv.authenticatedContext('uid-anyone').firestore()
const nobody = () => testEnv.unauthenticatedContext().firestore()

const closed = [
    'stats/live',
    'users/uid-anyone',
    'presence/b1/notes/n1',
    'anything/at-all'
]

describe('nothing else exists yet', () => {

    for (const path of closed) {

        it(`refuses reading /${path}`, async () => {
            await assertFails(getDoc(doc(signedIn(), path)))
            await assertFails(getDoc(doc(nobody(), path)))
        })

        it(`refuses writing /${path}`, async () => {
            await assertFails(setDoc(doc(signedIn(), path), { count: 1 }))
            await assertFails(setDoc(doc(nobody(), path), { count: 1 }))
        })

        it(`refuses deleting /${path}`, async () => {
            await assertFails(deleteDoc(doc(signedIn(), path)))
        })
    }
})
