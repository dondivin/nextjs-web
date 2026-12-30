/* The rule itself, without imports: used by the hub and by the relations (see privacy.ts). */
export type SeenPolicy = 'everyone' | 'contacts' | 'nobody'
export type Privacy = { seen: SeenPolicy; contacts: Set<string>; blocked: Set<string> }

/** may these two see each other's "online" and "last seen"? (the same answer for both) */
export function seeEachOther(a: string | null | undefined, b: string | null | undefined, pair: 'contact' | 'blocked' | null) {
  if (pair === 'blocked' || a === 'nobody' || b === 'nobody') return false
  return pair === 'contact' || (a !== 'contacts' && b !== 'contacts')
}
