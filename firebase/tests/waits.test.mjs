// /waits/{waitId} — somebody standing outside with an unlit cigarette.
//
// Thirty seconds, one false-to-true transition of `paired`, and a `litAt`
// pinned to this moment: the shared instant both devices burn from, which is
// the whole mechanism behind two cigarettes ending on the same second.

import { after, before, beforeEach, describe, it } from 'node:test'

import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing'
import { deleteDoc, doc, getDoc, setDoc, updateDoc } from 'firebase/firestore'

import { courtyard, design, hash, hours, minutes, plant, seconds } from './courtyard.mjs'

const WAITER = 'uid-waiter'
const JOINER = 'uid-joiner'
const SOMEBODY_ELSE = 'uid-somebody-else'

let testEnv

before(async () => { testEnv = await courtyard('waits') })
after(async () => { await testEnv.cleanup() })
beforeEach(async () => { await testEnv.clearFirestore() })

const as = (uid) => testEnv.authenticatedContext(uid).firestore()
const nobody = () => testEnv.unauthenticatedContext().firestore()

/// A wait as `BreakWait.opening` builds one: thirty seconds, nobody joined.
function aWait(waitId, uid, {
    createdAt = new Date(),
    expires,
    name = 'Charcoal Gull',
    paired = false
} = {}) {
    const expiresAt = expires ?? new Date(createdAt.getTime() + seconds(30))
    return {
        waiterHash: hash(uid, waitId),
        createdAt,
        expiresAt,
        name,
        country: 'DK',
        tzOffset: 3600,
        design,
        paired
    }
}

/// What a joiner writes when they take the free chair.
const joining = (litAt = new Date()) => ({
    paired: true,
    partnerName: 'Ashen Heron',
    partnerDesign: design,
    partnerCountry: 'SE',
    partnerTzOffset: 3600,
    litAt
})

describe('waits: stepping outside', () => {

    it('opens a thirty-second wait', async () => {
        await assertSucceeds(setDoc(doc(as(WAITER), 'waits/w1'), aWait('w1', WAITER)))
    })

    it('refuses a waiter hash that is not yours', async () => {
        await assertFails(setDoc(doc(as(WAITER), 'waits/w2'), aWait('w2', JOINER)))
    })

    it('refuses a waiter hash rolled for a different document', async () => {
        const forged = { ...aWait('w3', WAITER), waiterHash: hash(WAITER, 'some-other-wait') }
        await assertFails(setDoc(doc(as(WAITER), 'waits/w3'), forged))
    })

    it('refuses stepping outside already paired up', async () => {
        await assertFails(setDoc(doc(as(WAITER), 'waits/w4'), aWait('w4', WAITER, { paired: true })))
    })

    it('refuses a wait with the wrong lifetime', async () => {
        const createdAt = new Date()
        const expires = new Date(createdAt.getTime() + seconds(50))
        await assertFails(setDoc(doc(as(WAITER), 'waits/w5'), aWait('w5', WAITER, { createdAt, expires })))
    })

    it('refuses a wait of exactly forty-five seconds, which is the edge of the window', async () => {
        const createdAt = new Date()
        const expires = new Date(createdAt.getTime() + seconds(45))
        await assertFails(setDoc(doc(as(WAITER), 'waits/w6'), aWait('w6', WAITER, { createdAt, expires })))
    })

    it('refuses a wait that expires before it was made', async () => {
        const createdAt = new Date()
        const expires = new Date(createdAt.getTime() - seconds(1))
        await assertFails(setDoc(doc(as(WAITER), 'waits/w7'), aWait('w7', WAITER, { createdAt, expires })))
    })

    it('refuses a wait dated into the future', async () => {
        const createdAt = new Date(Date.now() + minutes(10))
        await assertFails(setDoc(doc(as(WAITER), 'waits/w8'), aWait('w8', WAITER, { createdAt })))
    })

    it('refuses a nameless waiter', async () => {
        await assertFails(setDoc(doc(as(WAITER), 'waits/w9'), aWait('w9', WAITER, { name: '' })))
    })

    it('refuses a name longer than thirty-two characters', async () => {
        await assertFails(setDoc(doc(as(WAITER), 'waits/w10'), aWait('w10', WAITER, { name: 'x'.repeat(33) })))
    })

    it('refuses timestamps that are not timestamps', async () => {
        const text = { ...aWait('w11', WAITER), expiresAt: 'in thirty seconds' }
        await assertFails(setDoc(doc(as(WAITER), 'waits/w11'), text))
    })

    it('refuses anyone who is not signed in', async () => {
        await assertFails(setDoc(doc(nobody(), 'waits/w12'), aWait('w12', WAITER)))
    })
})

describe('waits: reading the courtyard', () => {

    beforeEach(async () => {
        await setDoc(doc(as(WAITER), 'waits/w1'), aWait('w1', WAITER))
    })

    it('lets anyone signed in see who is waiting', async () => {
        await assertSucceeds(getDoc(doc(as(JOINER), 'waits/w1')))
    })

    it('refuses anyone who is not signed in', async () => {
        await assertFails(getDoc(doc(nobody(), 'waits/w1')))
    })
})

describe('waits: taking the free chair, exactly once', () => {

    let opened

    beforeEach(async () => {
        opened = aWait('w1', WAITER)
        await setDoc(doc(as(WAITER), 'waits/w1'), opened)
    })

    it('lets the first person to sit down sit down', async () => {
        await assertSucceeds(updateDoc(doc(as(JOINER), 'waits/w1'), joining()))
    })

    it('refuses the waiter keeping themselves company', async () => {
        await assertFails(updateDoc(doc(as(WAITER), 'waits/w1'), joining()))
    })

    it('refuses a second person joining a wait that is already paired', async () => {
        await assertSucceeds(updateDoc(doc(as(JOINER), 'waits/w1'), joining()))
        await assertFails(updateDoc(doc(as(SOMEBODY_ELSE), 'waits/w1'), {
            ...joining(),
            partnerName: 'Slate Tern'
        }))
    })

    it('refuses the same person joining twice', async () => {
        await assertSucceeds(updateDoc(doc(as(JOINER), 'waits/w1'), joining()))
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), joining()))
    })

    it('refuses un-pairing it', async () => {
        await assertSucceeds(updateDoc(doc(as(JOINER), 'waits/w1'), joining()))
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), { paired: false }))
    })

    it('refuses an edit that does not join it', async () => {
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), { name: 'Slate Tern' }))
    })

    it('refuses joining with no shared instant', async () => {
        const { litAt, ...withoutLitAt } = joining()
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), withoutLitAt))
    })

    it('refuses a shared instant in the past, which would hand over a half-burned cigarette', async () => {
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), joining(new Date(Date.now() - minutes(5)))))
    })

    it('refuses a shared instant in the future, which would stall the waiter', async () => {
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), joining(new Date(Date.now() + minutes(5)))))
    })

    it('refuses a shared instant that is not a timestamp', async () => {
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), { ...joining(), litAt: 'now' }))
    })

    it('refuses joining with no partner name', async () => {
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), { paired: true, litAt: new Date() }))
    })

    it('refuses an empty partner name', async () => {
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), { ...joining(), partnerName: '' }))
    })

    it('refuses a partner name longer than thirty-two characters', async () => {
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), { ...joining(), partnerName: 'x'.repeat(33) }))
    })

    it('refuses joining while renaming the waiter', async () => {
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), { ...joining(), name: 'Slate Tern' }))
    })

    it('refuses joining while extending the wait', async () => {
        const expiresAt = new Date(opened.expiresAt.getTime() + minutes(5))
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), { ...joining(), expiresAt }))
    })

    it('refuses joining while rewriting the waiter hash', async () => {
        const waiterHash = hash(JOINER, 'w1')
        await assertFails(updateDoc(doc(as(JOINER), 'waits/w1'), { ...joining(), waiterHash }))
    })

    it('refuses anyone who is not signed in', async () => {
        await assertFails(updateDoc(doc(nobody(), 'waits/w1'), joining()))
    })
})

describe('waits: taking the bins out', () => {

    it('lets the waiter delete their own wait', async () => {
        await setDoc(doc(as(WAITER), 'waits/w1'), aWait('w1', WAITER))
        await assertSucceeds(deleteDoc(doc(as(WAITER), 'waits/w1')))
    })

    it('lets the waiter delete a paired wait the moment they light up', async () => {
        await setDoc(doc(as(WAITER), 'waits/w1'), aWait('w1', WAITER))
        await assertSucceeds(updateDoc(doc(as(JOINER), 'waits/w1'), joining()))
        await assertSucceeds(deleteDoc(doc(as(WAITER), 'waits/w1')))
    })

    it('refuses deleting somebody else\'s fresh wait', async () => {
        await setDoc(doc(as(WAITER), 'waits/w1'), aWait('w1', WAITER))
        await assertFails(deleteDoc(doc(as(JOINER), 'waits/w1')))
    })

    it('refuses deleting somebody else\'s wait that only just expired', async () => {
        const createdAt = new Date(Date.now() - minutes(1))
        await plant(testEnv, 'waits/w1', aWait('w1', WAITER, { createdAt }))
        await assertFails(deleteDoc(doc(as(JOINER), 'waits/w1')))
    })

    it('lets anyone sweep up a wait that expired over five minutes ago', async () => {
        const createdAt = new Date(Date.now() - hours(1))
        await plant(testEnv, 'waits/w1', aWait('w1', WAITER, { createdAt }))
        await assertSucceeds(deleteDoc(doc(as(JOINER), 'waits/w1')))
    })

    it('refuses anyone who is not signed in', async () => {
        await setDoc(doc(as(WAITER), 'waits/w1'), aWait('w1', WAITER))
        await assertFails(deleteDoc(doc(nobody(), 'waits/w1')))
    })
})
