import type { GlobalConfig } from 'payload'
import { anyone, roles } from '../access'
import { localizedText } from '../fields/localizedText'

export const SiteSettings: GlobalConfig = {
  slug: 'site-settings',
  label: 'Site settings',
  admin: { group: 'Settings' },
  access: { read: anyone, update: roles('editor') },
  fields: [
    { type: 'row', fields: [
      { name: 'siteName', type: 'text', required: true, defaultValue: 'TalkBie', admin: { width: '50%' } },
      { name: 'defaultPartner', type: 'relationship', relationTo: 'partners', admin: { width: '50%', description: 'Partner shown to first-time visitors' } },
    ] },
    { name: 'agentName', type: 'text', admin: { description: 'Name visitors see in the direct chat with your team' } },
    localizedText('helpline', 'Gambling helpline', { description: 'Shown in the footer’s responsible-gambling note, per language.' }),
    localizedText('companyLine', 'Company / licence line', { description: 'Footer line with company and licence details, per language.' }),
    // who runs TalkBie: named in the privacy policy and on the "delete your account" page (both stores ask for it)
    { name: 'legalName', type: 'text', maxLength: 120, admin: { description: 'The person or company that runs TalkBie, as on Google Play and the App Store. Shown in the privacy policy.' } },
    { name: 'legalAddress', type: 'text', maxLength: 200, admin: { description: 'City and country, or a full address. Shown in the privacy policy.' } },
    { name: 'privacyEmail', type: 'email', admin: { description: 'Where people write about their data or to have their account deleted. Shown in the privacy policy and on the account deletion page.' } },
    // brand + search (managed in the back office: Site settings → Brand & search)
    { name: 'logo', type: 'upload', relationTo: 'media', admin: { description: 'Square logo (stored as 512×512 PNG). Used in the nav, chat, back office, browser tab, home-screen icon and search engines.' } },
    // a wordmark rarely reads at 16 px: an optional small square mark for the browser tab / home screen / search results
    { name: 'icon', type: 'upload', relationTo: 'media', admin: { description: 'Optional browser-tab / app icon (square, empty margins trimmed). Without it the icon is made from the logo on a dark tile.' } },
    // no longer used: each partner has its own first-screen picture (partners.heroImage). Kept hidden so old data isn't lost.
    { name: 'heroImage', type: 'upload', relationTo: 'media', admin: { hidden: true } },
    { name: 'shareImage', type: 'upload', relationTo: 'media', admin: { description: 'Optional 1200×630 image for link previews (WhatsApp, Facebook, X…). Without it one is made from the logo.' } },
    localizedText('seoDescription', 'Search description', { textarea: true, description: 'What search engines show under the site name, per language (about 150 characters).' }),
  ],
}
