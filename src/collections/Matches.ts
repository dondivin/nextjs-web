import type { CollectionConfig } from 'payload'
import { anyone, roles } from '../access'
import { onMatchesChange } from '../chat/hooks'

export { SPORT_OPTIONS } from '../lib/options'
import { SPORT_OPTIONS } from '../lib/options'

/** Matches on the board. Each match also gets its own chat room. */
export const Matches: CollectionConfig = {
  slug: 'matches',
  admin: { useAsTitle: 'title', defaultColumns: ['title', 'sport', 'status', 'startsAt', 'order', 'active'], group: 'Content' },
  defaultSort: 'order',
  access: { read: anyone, create: roles('editor', 'moderator'), update: roles('editor', 'moderator'), delete: roles('editor', 'moderator') },
  hooks: {
    beforeChange: [({ data }) => { data.title = `${data.home || '?'} v ${data.away || '?'}`; return data }],
    afterChange: [onMatchesChange],
    afterDelete: [onMatchesChange],
  },
  fields: [
    { name: 'title', type: 'text', admin: { hidden: true } },
    { type: 'row', fields: [
      { name: 'sport', type: 'select', required: true, defaultValue: 'football', options: SPORT_OPTIONS, admin: { width: '25%' } },
      { name: 'league', type: 'text', admin: { width: '45%' } },
      { name: 'order', type: 'number', defaultValue: 0, admin: { width: '15%' } },
      { name: 'active', type: 'checkbox', defaultValue: true, admin: { width: '15%' } },
    ] },
    { type: 'row', fields: [
      { name: 'home', type: 'text', required: true, admin: { width: '50%' } },
      { name: 'away', type: 'text', required: true, admin: { width: '50%' } },
    ] },
    { type: 'row', fields: [
      { name: 'status', type: 'select', required: true, index: true, defaultValue: 'upcoming', options: [{ label: 'Upcoming', value: 'upcoming' }, { label: 'Live', value: 'live' }, { label: 'Full time', value: 'ft' }], admin: { width: '25%' } },
      { name: 'startsAt', type: 'date', index: true, admin: { width: '35%', date: { pickerAppearance: 'dayAndTime' } } },
      { name: 'minute', type: 'number', admin: { width: '15%', condition: (_, s) => s?.status === 'live' } },
      { name: 'scoreHome', type: 'number', admin: { width: '12%', condition: (_, s) => s?.status !== 'upcoming' } },
      { name: 'scoreAway', type: 'number', admin: { width: '13%', condition: (_, s) => s?.status !== 'upcoming' } },
    ] },
    { type: 'row', fields: [
      // where the match comes from: typed by the team, or kept up to date by API-Football (src/football/sync.ts)
      { name: 'source', type: 'select', defaultValue: 'manual', options: [{ label: 'Typed by the team', value: 'manual' }, { label: 'API-Football', value: 'api' }], admin: { width: '25%', readOnly: true } },
      { name: 'apiId', type: 'number', index: true, admin: { width: '25%', readOnly: true, condition: (_, s) => s?.source === 'api' } },
      // the sync hides finished / cancelled / no longer followed matches with this (the team's own switch is `active`)
      { name: 'syncHidden', type: 'checkbox', defaultValue: false, admin: { width: '25%', readOnly: true, condition: (_, s) => s?.source === 'api' } },
      { name: 'period', type: 'text', admin: { width: '25%', readOnly: true, condition: (_, s) => s?.source === 'api', description: 'API status code (HT, 2H, ET, P…)' } },
    ] },
    { type: 'row', fields: [
      { name: 'homeLogo', type: 'text', admin: { width: '50%', condition: (_, s) => s?.source === 'api' } },
      { name: 'awayLogo', type: 'text', admin: { width: '50%', condition: (_, s) => s?.source === 'api' } },
    ] },
    { type: 'row', fields: [
      // for the "All matches" page filters (API-Football fills them; a typed match can have a country too)
      { name: 'country', type: 'text', admin: { width: '50%' } },
      { name: 'leagueLogo', type: 'text', admin: { width: '50%', condition: (_, s) => s?.source === 'api' } },
    ] },
    { type: 'row', fields: [
      { name: 'oddsHome', type: 'number', admin: { width: '33%', step: 0.01, description: '1' } },
      { name: 'oddsDraw', type: 'number', admin: { width: '33%', step: 0.01, description: 'X — leave empty for sports without a draw' } },
      { name: 'oddsAway', type: 'number', admin: { width: '34%', step: 0.01, description: '2' } },
    ] },
    // the last odds before kick-off, kept after it starts (oddsHome… then follow the live odds): Results page, history
    { type: 'row', fields: [
      { name: 'preOddsHome', type: 'number', admin: { width: '33%', step: 0.01, description: '1 before kick-off' } },
      { name: 'preOddsDraw', type: 'number', admin: { width: '33%', step: 0.01, description: 'X before kick-off' } },
      { name: 'preOddsAway', type: 'number', admin: { width: '34%', step: 0.01, description: '2 before kick-off' } },
    ] },
    // API-Football: statistics, line-ups, timeline… (src/football/details.ts). Never sent with the board's live updates.
    { name: 'details', type: 'json', admin: { readOnly: true, description: 'Full match details from API-Football' } },
    { name: 'detailsAt', type: 'date', index: true, admin: { readOnly: true, position: 'sidebar' } },
  ],
}
