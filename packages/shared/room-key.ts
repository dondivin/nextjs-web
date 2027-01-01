/**
 * Groups and channels are two things with their own words: a group has members who join, a channel has followers. A text that
 * says it differently for a channel has a twin, `<key>.channel`; where there is none, both say the same.
 * (the app: OcTexts.roomText, apps/mobile/lib/ui/common/oc_form_model.dart)
 */
export function roomKey(strings: Record<string, string>, kind: string | null | undefined, key: string) {
  const own = key + '.channel'
  return kind === 'channel' && strings[own] ? own : key
}
