// /presence/{breakId} — a cigarette somebody is holding right now.
//
// What the rules have to hold: you may only publish as yourself, a break is
// five minutes and cannot be backdated or scheduled, a published break is
// immutable except for republishing the same one, and a document is deleted
// by its owner or by anybody once it is certainly litter.

import { after, before, beforeEach, describe, it } from 'node:test'

import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing'
import { deleteDoc, doc, getDoc, setDoc, updateDoc } from 'firebase/firestore'

import { courtyard, design, hash, hours, minutes, plant } from './courtyard.mjs'

const ME = 'uid-me'
const STRANGER = 'uid-stranger'

let testEnv

before(async () => { testEnv = await courtyard('presence') })
after(async () => { await testEnv.cleanup() })
beforeEach(async () => { await testEnv.clearFirestore() })

const mine = () => testEnv.authenticatedContext(ME).firestore()
const theirs = () => testEnv.authenticatedContext(STRANGER).firestore()
const nobody = () => testEnv.unauthenticatedContext().firestore()

/// A presence document as `BreakPresence.starting` builds one, with the
/// fields the rules actually read left open to be spoiled per test.
function aBreak(breakId, uid, { startedAt = new Date(), ends, name = 'Charcoal Gull' } = {}) {
    const endsAt = ends ?? new Date(startedAt.getTime() + minutes(5))
    return {
        ownerHash: hash(uid, breakId),
        startedAt,
        endsAt,
        name,
        country: 'DK',
        tzOffset: 3600,
        design
    }
}

describe('presence: lighting up', () => {

    it('publishes a five-minute break that starts now', async () => {
        await assertSucceeds(setDoc(doc(mine(), 'presence/b1'), aBreak('b1', ME)))
    })

    it('publishes a break that is already under way, because the app was killed mid-cigarette', async () => {
        const startedAt = new Date(Date.now() - minutes(2))
        await assertSucceeds(setDoc(doc(mine(), 'presence/b2'), aBreak('b2', ME, { startedAt })))
    })

    it('refuses an owner hash that is not yours', async () => {
        // The hash is right for this document, but it is the stranger's.
        await assertFails(setDoc(doc(mine(), 'presence/b3'), aBreak('b3', STRANGER)))
    })

    it('refuses an owner hash rolled for a different document', async () => {
        const forged = { ...aBreak('b4', ME), ownerHash: hash(ME, 'some-other-break') }
        await assertFails(setDoc(doc(mine(), 'presence/b4'), forged))
    })

    it('refuses a backdated break', async () => {
        // Started an hour ago, so it also ended before now.
        const startedAt = new Date(Date.now() - hours(1))
        await assertFails(setDoc(doc(mine(), 'presence/b5'), aBreak('b5', ME, { startedAt })))
    })

    it('refuses a break scheduled for later', async () => {
        const startedAt = new Date(Date.now() + minutes(10))
        await assertFails(setDoc(doc(mine(), 'presence/b6'), aBreak('b6', ME, { startedAt })))
    })

    it('refuses a break longer than six minutes', async () => {
        const startedAt = new Date()
        const ends = new Date(startedAt.getTime() + minutes(10))
        await assertFails(setDoc(doc(mine(), 'presence/b7'), aBreak('b7', ME, { startedAt, ends })))
    })

    it('refuses a break of exactly six minutes, which is the edge of the window', async () => {
        const startedAt = new Date()
        const ends = new Date(startedAt.getTime() + minutes(6))
        await assertFails(setDoc(doc(mine(), 'presence/b8'), aBreak('b8', ME, { startedAt, ends })))
    })

    it('refuses a break that ends before it starts', async () => {
        const startedAt = new Date()
        await assertFails(setDoc(doc(mine(), 'presence/b9'), aBreak('b9', ME, { startedAt, ends: startedAt })))
    })

    it('refuses a nameless cigarette', async () => {
        await assertFails(setDoc(doc(mine(), 'presence/b10'), aBreak('b10', ME, { name: '' })))
    })

    it('refuses a name longer than thirty-two characters', async () => {
        const name = 'x'.repeat(33)
        await assertFails(setDoc(doc(mine(), 'presence/b11'), aBreak('b11', ME, { name })))
    })

    it('refuses timestamps that are not timestamps', async () => {
        const text = { ...aBreak('b12', ME), endsAt: 'in five minutes' }
        await assertFails(setDoc(doc(mine(), 'presence/b12'), text))
    })

    it('refuses anyone who is not signed in', async () => {
        await assertFails(setDoc(doc(nobody(), 'presence/b13'), aBreak('b13', ME)))
    })
})

describe('presence: reading the courtyard', () => {

    beforeEach(async () => {
        await setDoc(doc(mine(), 'presence/b1'), aBreak('b1', ME))
    })

    it('lets anyone signed in see who is lit', async () => {
        await assertSucceeds(getDoc(doc(theirs(), 'presence/b1')))
    })

    it('refuses anyone who is not signed in', async () => {
        await assertFails(getDoc(doc(nobody(), 'presence/b1')))
    })
})

describe('presence: a published break is not editable', () => {

    let published

    beforeEach(async () => {
        published = aBreak('b1', ME)
        await setDoc(doc(mine(), 'presence/b1'), published)
    })

    it('lets the owner republish the same break', async () => {
        // The one permitted update: same break, same times, same name, after
        // the app came back. Note that the rules do permit this - "no update
        // at all" would be a stricter rule than the one written.
        await assertSucceeds(setDoc(doc(mine(), 'presence/b1'), published))
    })

    it('lets the owner republish it with the ash knocked off and a cigarette that looks different', async () => {
        // What a break is allowed to say about itself while it burns: the
        // taps on the ash, and the design, which can be changed with the
        // cigarette lit. Written whole, the way the app writes it.
        await assertSucceeds(setDoc(doc(mine(), 'presence/b1'), {
            ...published,
            design: { ...design, paperColor: 'black', length: 0.6 },
            ashTaps: 3,
            ashDrops: 1,
            ashedAt: new Date()
        }))
    })

    it('refuses a stranger knocking the ash off somebody else\'s cigarette', async () => {
        await assertFails(updateDoc(doc(theirs(), 'presence/b1'), { ashTaps: 1 }))
    })

    it('refuses the owner extending their own break', async () => {
        const endsAt = new Date(published.endsAt.getTime() + minutes(5))
        await assertFails(updateDoc(doc(mine(), 'presence/b1'), { endsAt }))
    })

    it('refuses the owner renaming their own break halfway through it', async () => {
        await assertFails(updateDoc(doc(mine(), 'presence/b1'), { name: 'Someone Else' }))
    })

    it('refuses a stranger editing it', async () => {
        await assertFails(updateDoc(doc(theirs(), 'presence/b1'), { name: 'Charcoal Gull' }))
    })

    it('refuses a stranger taking it over by rewriting the owner hash', async () => {
        await assertFails(updateDoc(doc(theirs(), 'presence/b1'), { ownerHash: hash(STRANGER, 'b1') }))
    })
})

describe('presence: taking the bins out', () => {

    it('lets the owner delete their own break', async () => {
        await setDoc(doc(mine(), 'presence/b1'), aBreak('b1', ME))
        await assertSucceeds(deleteDoc(doc(mine(), 'presence/b1')))
    })

    it('refuses a stranger deleting a break that is still burning', async () => {
        await setDoc(doc(mine(), 'presence/b1'), aBreak('b1', ME))
        await assertFails(deleteDoc(doc(theirs(), 'presence/b1')))
    })

    it('refuses a stranger deleting one that only just went out', async () => {
        // Ended ten minutes ago: over, but not yet certainly litter.
        const startedAt = new Date(Date.now() - minutes(15))
        await plant(testEnv, 'presence/b1', aBreak('b1', ME, { startedAt }))
        await assertFails(deleteDoc(doc(theirs(), 'presence/b1')))
    })

    it('lets anyone sweep up a break that expired over an hour ago', async () => {
        const startedAt = new Date(Date.now() - hours(3))
        await plant(testEnv, 'presence/b1', aBreak('b1', ME, { startedAt }))
        await assertSucceeds(deleteDoc(doc(theirs(), 'presence/b1')))
    })

    it('lets the owner delete a break from a launch they were killed during', async () => {
        const startedAt = new Date(Date.now() - minutes(15))
        await plant(testEnv, 'presence/b1', aBreak('b1', ME, { startedAt }))
        await assertSucceeds(deleteDoc(doc(mine(), 'presence/b1')))
    })

    it('refuses anyone who is not signed in', async () => {
        await setDoc(doc(mine(), 'presence/b1'), aBreak('b1', ME))
        await assertFails(deleteDoc(doc(nobody(), 'presence/b1')))
    })
})
