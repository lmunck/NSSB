// /asks/{askId} — an open request for a light, eight seconds long.
//
// The load-bearing part is the update rule: exactly one false-to-true
// transition of `claimed`, by somebody other than the asker, with everything
// about the ask itself unchanged. That is how the race between two people
// reaching for their lighter is settled by the server rather than by a client.

import { after, before, beforeEach, describe, it } from 'node:test'

import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing'
import { deleteDoc, doc, getDoc, setDoc, updateDoc } from 'firebase/firestore'

import { courtyard, design, hash, hours, minutes, plant, seconds } from './courtyard.mjs'

const ASKER = 'uid-asker'
const GIVER = 'uid-giver'
const SOMEBODY_ELSE = 'uid-somebody-else'

let testEnv

before(async () => { testEnv = await courtyard('asks') })
after(async () => { await testEnv.cleanup() })
beforeEach(async () => { await testEnv.clearFirestore() })

const as = (uid) => testEnv.authenticatedContext(uid).firestore()
const nobody = () => testEnv.unauthenticatedContext().firestore()

/// An ask as `BreakAsk.opening` builds one: eight seconds, unanswered.
function anAsk(askId, uid, {
    createdAt = new Date(),
    expires,
    name = 'Charcoal Gull',
    claimed = false
} = {}) {
    const expiresAt = expires ?? new Date(createdAt.getTime() + seconds(8))
    return {
        askerHash: hash(uid, askId),
        createdAt,
        expiresAt,
        name,
        country: 'DK',
        tzOffset: 3600,
        design,
        claimed
    }
}

/// What a giver writes when they answer.
const theAnswer = {
    claimed: true,
    giverName: 'Ashen Heron',
    giverDesign: design,
    giverProgress: 0.4,
    giverCountry: 'SE',
    giverTzOffset: 3600
}

describe('asks: asking for a light', () => {

    it('opens an eight-second ask', async () => {
        await assertSucceeds(setDoc(doc(as(ASKER), 'asks/a1'), anAsk('a1', ASKER)))
    })

    it('refuses an asker hash that is not yours', async () => {
        await assertFails(setDoc(doc(as(ASKER), 'asks/a2'), anAsk('a2', GIVER)))
    })

    it('refuses an asker hash rolled for a different document', async () => {
        const forged = { ...anAsk('a3', ASKER), askerHash: hash(ASKER, 'some-other-ask') }
        await assertFails(setDoc(doc(as(ASKER), 'asks/a3'), forged))
    })

    it('refuses an ask that is born already answered', async () => {
        await assertFails(setDoc(doc(as(ASKER), 'asks/a4'), anAsk('a4', ASKER, { claimed: true })))
    })

    it('refuses an ask with the wrong lifetime', async () => {
        const createdAt = new Date()
        const expires = new Date(createdAt.getTime() + seconds(25))
        await assertFails(setDoc(doc(as(ASKER), 'asks/a5'), anAsk('a5', ASKER, { createdAt, expires })))
    })

    it('refuses an ask of exactly twenty seconds, which is the edge of the window', async () => {
        const createdAt = new Date()
        const expires = new Date(createdAt.getTime() + seconds(20))
        await assertFails(setDoc(doc(as(ASKER), 'asks/a6'), anAsk('a6', ASKER, { createdAt, expires })))
    })

    it('refuses an ask that expires before it was made', async () => {
        const createdAt = new Date()
        const expires = new Date(createdAt.getTime() - seconds(1))
        await assertFails(setDoc(doc(as(ASKER), 'asks/a7'), anAsk('a7', ASKER, { createdAt, expires })))
    })

    it('refuses an ask dated into the future', async () => {
        const createdAt = new Date(Date.now() + minutes(10))
        await assertFails(setDoc(doc(as(ASKER), 'asks/a8'), anAsk('a8', ASKER, { createdAt })))
    })

    it('refuses a nameless asker', async () => {
        await assertFails(setDoc(doc(as(ASKER), 'asks/a9'), anAsk('a9', ASKER, { name: '' })))
    })

    it('refuses a name longer than thirty-two characters', async () => {
        await assertFails(setDoc(doc(as(ASKER), 'asks/a10'), anAsk('a10', ASKER, { name: 'x'.repeat(33) })))
    })

    it('refuses timestamps that are not timestamps', async () => {
        const text = { ...anAsk('a11', ASKER), expiresAt: 'in eight seconds' }
        await assertFails(setDoc(doc(as(ASKER), 'asks/a11'), text))
    })

    it('refuses anyone who is not signed in', async () => {
        await assertFails(setDoc(doc(nobody(), 'asks/a12'), anAsk('a12', ASKER)))
    })

    it('allows an ask that is already over, which presence would refuse', async () => {
        // Not a rule anyone wrote on purpose, and not a hole worth one: the
        // create rule pins the *length* of an ask and how far into the future
        // it may be dated, but unlike presence it never says the ask must
        // still be running. An already-expired ask is filtered out by every
        // reader and is sweepable litter five minutes later. Asserted here so
        // that the day somebody adds `expiresAt > request.time` this test
        // fails and says what changed, rather than the gap being discovered
        // twice.
        const createdAt = new Date(Date.now() - minutes(30))
        await assertSucceeds(setDoc(doc(as(ASKER), 'asks/a13'), anAsk('a13', ASKER, { createdAt })))
    })
})

describe('asks: reading the courtyard', () => {

    beforeEach(async () => {
        await setDoc(doc(as(ASKER), 'asks/a1'), anAsk('a1', ASKER))
    })

    it('lets anyone signed in see an open ask', async () => {
        await assertSucceeds(getDoc(doc(as(GIVER), 'asks/a1')))
    })

    it('refuses anyone who is not signed in', async () => {
        await assertFails(getDoc(doc(nobody(), 'asks/a1')))
    })
})

describe('asks: answering one, exactly once', () => {

    let opened

    beforeEach(async () => {
        opened = anAsk('a1', ASKER)
        await setDoc(doc(as(ASKER), 'asks/a1'), opened)
    })

    it('lets the first person to answer answer it', async () => {
        await assertSucceeds(updateDoc(doc(as(GIVER), 'asks/a1'), theAnswer))
    })

    it('refuses the asker answering their own ask', async () => {
        await assertFails(updateDoc(doc(as(ASKER), 'asks/a1'), theAnswer))
    })

    it('refuses a second person answering one that is already answered', async () => {
        await assertSucceeds(updateDoc(doc(as(GIVER), 'asks/a1'), theAnswer))
        await assertFails(updateDoc(doc(as(SOMEBODY_ELSE), 'asks/a1'), {
            ...theAnswer,
            giverName: 'Slate Tern'
        }))
    })

    it('refuses the same person answering twice', async () => {
        await assertSucceeds(updateDoc(doc(as(GIVER), 'asks/a1'), theAnswer))
        await assertFails(updateDoc(doc(as(GIVER), 'asks/a1'), theAnswer))
    })

    it('refuses un-answering it', async () => {
        await assertSucceeds(updateDoc(doc(as(GIVER), 'asks/a1'), theAnswer))
        await assertFails(updateDoc(doc(as(GIVER), 'asks/a1'), { claimed: false }))
    })

    it('refuses an edit that does not answer it', async () => {
        await assertFails(updateDoc(doc(as(GIVER), 'asks/a1'), { name: 'Slate Tern' }))
    })

    it('refuses an answer that renames the asker', async () => {
        await assertFails(updateDoc(doc(as(GIVER), 'asks/a1'), { ...theAnswer, name: 'Slate Tern' }))
    })

    it('refuses an answer that extends the ask', async () => {
        const expiresAt = new Date(opened.expiresAt.getTime() + minutes(5))
        await assertFails(updateDoc(doc(as(GIVER), 'asks/a1'), { ...theAnswer, expiresAt }))
    })

    it('refuses an answer that rewrites the asker hash', async () => {
        const askerHash = hash(GIVER, 'a1')
        await assertFails(updateDoc(doc(as(GIVER), 'asks/a1'), { ...theAnswer, askerHash }))
    })

    it('refuses an answer with no giver name', async () => {
        await assertFails(updateDoc(doc(as(GIVER), 'asks/a1'), { claimed: true }))
    })

    it('refuses an answer with an empty giver name', async () => {
        await assertFails(updateDoc(doc(as(GIVER), 'asks/a1'), { ...theAnswer, giverName: '' }))
    })

    it('refuses a giver name longer than thirty-two characters', async () => {
        await assertFails(updateDoc(doc(as(GIVER), 'asks/a1'), { ...theAnswer, giverName: 'x'.repeat(33) }))
    })

    it('refuses anyone who is not signed in', async () => {
        await assertFails(updateDoc(doc(nobody(), 'asks/a1'), theAnswer))
    })
})

describe('asks: taking a light from a cigarette that offers one', () => {

    /// A break as `BreakPresence.starting` builds one, by the giver.
    function aBreak({ autoLight, startedAt = new Date(), name = 'Ashen Heron' } = {}) {
        const lit = {
            ownerHash: hash(GIVER, 'b1'),
            startedAt,
            endsAt: new Date(startedAt.getTime() + minutes(5)),
            name,
            country: 'SE',
            tzOffset: 3600,
            design
        }
        return autoLight === undefined ? lit : { ...lit, autoLight }
    }

    /// What the asker writes when they take one: the same answer, plus
    /// whose it was and when.
    const taken = { ...theAnswer, giverBreakId: 'b1', claimedAt: new Date() }

    beforeEach(async () => {
        await setDoc(doc(as(ASKER), 'asks/a1'), anAsk('a1', ASKER))
    })

    it('lets the asker take a light from a break that offers one', async () => {
        await setDoc(doc(as(GIVER), 'presence/b1'), aBreak({ autoLight: true }))
        await assertSucceeds(updateDoc(doc(as(ASKER), 'asks/a1'), taken))
    })

    it('refuses taking one from a break that does not offer', async () => {
        await setDoc(doc(as(GIVER), 'presence/b1'), aBreak())
        await assertFails(updateDoc(doc(as(ASKER), 'asks/a1'), taken))
    })

    it('refuses taking one from a break that says it does not offer', async () => {
        await setDoc(doc(as(GIVER), 'presence/b1'), aBreak({ autoLight: false }))
        await assertFails(updateDoc(doc(as(ASKER), 'asks/a1'), taken))
    })

    it('refuses taking one from a break that is not there', async () => {
        await assertFails(updateDoc(doc(as(ASKER), 'asks/a1'), taken))
    })

    it('refuses taking one from a break that has gone out', async () => {
        const startedAt = new Date(Date.now() - minutes(10))
        await plant(testEnv, 'presence/b1', aBreak({ autoLight: true, startedAt }))
        await assertFails(updateDoc(doc(as(ASKER), 'asks/a1'), taken))
    })

    it('refuses taking one under a name the break does not have', async () => {
        await setDoc(doc(as(GIVER), 'presence/b1'), aBreak({ autoLight: true }))
        await assertFails(updateDoc(doc(as(ASKER), 'asks/a1'), { ...taken, giverName: 'Slate Tern' }))
    })

    it('still refuses the asker answering without naming a break', async () => {
        await setDoc(doc(as(GIVER), 'presence/b1'), aBreak({ autoLight: true }))
        await assertFails(updateDoc(doc(as(ASKER), 'asks/a1'), theAnswer))
    })

    it('refuses taking one twice', async () => {
        await setDoc(doc(as(GIVER), 'presence/b1'), aBreak({ autoLight: true }))
        await assertSucceeds(updateDoc(doc(as(ASKER), 'asks/a1'), taken))
        await assertFails(updateDoc(doc(as(ASKER), 'asks/a1'), taken))
    })

    it('refuses somebody else naming a break in their answer', async () => {
        await setDoc(doc(as(GIVER), 'presence/b1'), aBreak({ autoLight: true }))
        await assertFails(updateDoc(doc(as(SOMEBODY_ELSE), 'asks/a1'), taken))
    })

    it('still lets somebody answer by hand while a break is offering', async () => {
        await setDoc(doc(as(GIVER), 'presence/b1'), aBreak({ autoLight: true }))
        await assertSucceeds(updateDoc(doc(as(GIVER), 'asks/a1'), theAnswer))
    })

    it('lets a break turn the offer off, after which nobody can take one', async () => {
        // Republished as the app does it: the same break, whole, with the
        // field left out.
        const startedAt = new Date()
        await setDoc(doc(as(GIVER), 'presence/b1'), aBreak({ autoLight: true, startedAt }))
        await assertSucceeds(setDoc(doc(as(GIVER), 'presence/b1'), aBreak({ startedAt })))
        await assertFails(updateDoc(doc(as(ASKER), 'asks/a1'), taken))
    })
})

describe('asks: taking the bins out', () => {

    it('lets the asker delete their own ask', async () => {
        await setDoc(doc(as(ASKER), 'asks/a1'), anAsk('a1', ASKER))
        await assertSucceeds(deleteDoc(doc(as(ASKER), 'asks/a1')))
    })

    it('refuses deleting somebody else\'s fresh ask', async () => {
        await setDoc(doc(as(ASKER), 'asks/a1'), anAsk('a1', ASKER))
        await assertFails(deleteDoc(doc(as(GIVER), 'asks/a1')))
    })

    it('refuses deleting somebody else\'s ask that only just expired', async () => {
        const createdAt = new Date(Date.now() - minutes(1))
        await plant(testEnv, 'asks/a1', anAsk('a1', ASKER, { createdAt }))
        await assertFails(deleteDoc(doc(as(GIVER), 'asks/a1')))
    })

    it('lets anyone sweep up an ask that expired over five minutes ago', async () => {
        const createdAt = new Date(Date.now() - hours(1))
        await plant(testEnv, 'asks/a1', anAsk('a1', ASKER, { createdAt }))
        await assertSucceeds(deleteDoc(doc(as(GIVER), 'asks/a1')))
    })

    it('refuses anyone who is not signed in', async () => {
        await setDoc(doc(as(ASKER), 'asks/a1'), anAsk('a1', ASKER))
        await assertFails(deleteDoc(doc(nobody(), 'asks/a1')))
    })
})
