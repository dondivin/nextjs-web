/*
 * Who sees when I'm online, typing or was last here, and whether read receipts go out (Settings → Last seen).
 *  - `seenPolicy`: everyone · contacts (accepted private chats) · nobody. It works both ways: who hides it from someone
 *    doesn't see theirs either. A blocked pair never sees each other. The team always sees (moderation).
 *  - `readReceipts`: private chats only, both ways: "read" is kept only when both have it on. Groups always tell.
 * The hidden ones are left out by the server (hub.ts, pm.ts): no phone is told and asked to keep quiet.
 */
import type { Payload } from 'payload'
import { broadcast, setPrivacy, toUid } from './hub'
import { ChatError, type Ctx } from './service'
import { logChange } from './sync'
import { contactViews, pairsOf } from './pm'
import type { Privacy, SeenPolicy } from './seen'

const POLICIES: SeenPolicy[] = ['everyone', 'contacts', 'nobody']

/** what a live connection needs to know about its owner */
export async function privacyOf(payload: Payload, member: { id: string | number; seenPolicy?: string | null } | null): Promise<Privacy | undefined> {
  if (!member) return undefined
  const { contacts, blocked } = await pairsOf(payload, String(member.id))
  return { seen: (member.seenPolicy as SeenPolicy) || 'everyone', contacts, blocked }
}

/** `privacy` {seen?, readReceipts?} → both as they are now */
export async function privacy(ctx: Ctx, b: Record<string, unknown>) {
  if (ctx.viewer.kind !== 'member' || !ctx.member) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  const seen = b.seen === undefined ? undefined : POLICIES.find((p) => p === b.seen)
  if (b.seen !== undefined && !seen) throw new ChatError(ctx.t('chat.err.notAllowed'))
  const receipts = typeof b.readReceipts === 'boolean' ? b.readReceipts : undefined
  const me = String(ctx.member.id), was = (ctx.member.seenPolicy as SeenPolicy) || 'everyone'
  if (seen !== undefined || receipts !== undefined) {
    await ctx.payload.update({ collection: 'members', id: me, overrideAccess: true, data: { ...(seen ? { seenPolicy: seen } : {}), ...(receipts !== undefined ? { readReceipts: receipts } : {}) } })
  }
  if (seen && seen !== was) {
    setPrivacy(me, { seen })
    // the last-seen time already on my contacts' phones (and theirs on mine) changes now, not at their next start
    for (const v of await contactViews(ctx.payload, me)) {
      await logChange(ctx.payload, 'u:' + v.of, 'rel', v.rel.uid)
      broadcast({ type: 'pm', uid: v.rel.uid, rel: v.rel }, toUid(v.of))
    }
  }
  return { seen: seen || was, readReceipts: receipts ?? ctx.member.readReceipts !== false }
}
