import { cached } from './data'
import { ChatError, type Ctx } from './service'

/*
 * J1 Who do you follow: the teams known from the matches (home and away, with their logos), and my own list, kept on
 * the account (`members.teams`, in `hello.me.teams`). The app puts their matches first.
 */
export const MAX_TEAMS = 30
type Body = Record<string, unknown>
export const teamList = (v: unknown) => (Array.isArray(v) ? [...new Set(v.filter((x): x is string => typeof x === 'string').map((x) => x.trim().slice(0, 60)).filter(Boolean))].slice(0, MAX_TEAMS) : [])

/** Teams from the last 2000 matches (most matches first), with a logo when the sync has one; `q` narrows it. */
export async function teams(ctx: Ctx, b: Body) {
  const all = await cached('teams', 10 * 60_000, async () => {
    const res = await ctx.payload.find({ collection: 'matches', sort: '-startsAt', limit: 2000, depth: 0, overrideAccess: true, select: { home: true, away: true, homeLogo: true, awayLogo: true, sport: true } })
    const byName = new Map<string, { name: string; logo: string | null; sport: string; n: number }>()
    for (const m of res.docs) {
      for (const [name, logo] of [[m.home, m.homeLogo], [m.away, m.awayLogo]] as const) {
        if (!name) continue
        const t = byName.get(name) ?? { name, logo: null, sport: m.sport || 'football', n: 0 }
        t.n++
        if (!t.logo && logo) t.logo = logo
        byName.set(name, t)
      }
    }
    return [...byName.values()].sort((a, b) => b.n - a.n || a.name.localeCompare(b.name))
  })
  const q = (typeof b.q === 'string' ? b.q : '').trim().toLowerCase()
  const list = q ? all.filter((t) => t.name.toLowerCase().includes(q)) : all
  return { teams: list.slice(0, 200).map(({ name, logo, sport }) => ({ name, logo, sport })) }
}

/** Replace my teams. */
export async function myTeams(ctx: Ctx, b: Body) {
  if (ctx.viewer.kind !== 'member' || !ctx.member) throw new ChatError(ctx.t('chat.err.notAllowed'), 403)
  const list = teamList(b.teams)
  await ctx.payload.update({ collection: 'members', id: ctx.member.id, data: { teams: list }, overrideAccess: true })
  return { teams: list }
}
