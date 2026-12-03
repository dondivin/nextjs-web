import type { GlobalConfig } from 'payload'
import { roles } from '../access'

/*
 * API-Football (api-football.com): which football matches the board gets automatically (src/football/sync.ts).
 * The API key itself is NOT stored here: it lives in the server's environment (API_FOOTBALL_KEY in .env).
 * Edited in the back office → Matches → API-Football.
 */
export const FootballSettings: GlobalConfig = {
  slug: 'football-settings',
  label: 'API-Football',
  admin: { group: 'Settings' },
  access: { read: roles('editor', 'moderator'), update: roles('editor', 'moderator') },
  fields: [
    { name: 'enabled', type: 'checkbox', defaultValue: false, admin: { description: 'Fill the board with football matches from API-Football' } },
    {
      name: 'leagues',
      type: 'array',
      admin: { description: 'Competitions to follow (their matches appear on the board)' },
      fields: [
        { name: 'leagueId', type: 'number', required: true },
        { name: 'name', type: 'text', required: true },
        { name: 'country', type: 'text' },
        { name: 'logo', type: 'text' },
        // the competition's current season (API-Football asks for it); refreshed by the sync once a day
        { name: 'season', type: 'number', required: true },
      ],
    },
    { name: 'daysAhead', type: 'number', defaultValue: 2, min: 0, max: 7, admin: { description: 'Upcoming matches shown: today + this many days' } },
    { name: 'keepFinishedHours', type: 'number', defaultValue: 3, min: 0, max: 48, admin: { description: 'No longer used for the board (finished matches leave it at the final whistle); the sync still marks them hidden after this many hours' } },
    { name: 'bookmakerId', type: 'number', admin: { description: 'Bookmaker whose 1 · X · 2 odds are shown (empty = no odds)' } },
    { name: 'bookmakerName', type: 'text' },
    // history cursor (src/football/ondemand.ts): the oldest day of results fetched so far, for which competitions, and
    // whether API-Football has nothing older (plan limit / ~400 days)
    { name: 'historyFrom', type: 'text', admin: { hidden: true } },
    { name: 'historyKey', type: 'text', admin: { hidden: true } },
    { name: 'historyDone', type: 'checkbox', admin: { hidden: true } },
    { name: 'matchEvents', type: 'checkbox', defaultValue: true, admin: { description: 'Post goals and cards in each match’s chat room as they happen' } },
  ],
}
