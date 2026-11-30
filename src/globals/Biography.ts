import type { Field, GlobalConfig } from 'payload'
import { anyone, roles } from '../access'
import { localizedText } from '../fields/localizedText'

/*
 * The owner's biography page (/<locale>/about), edited in the back office → Biography.
 * Every text is per language ([{ locale, value }]); a text missing in a language falls back to the default language.
 * Sections are free: the team adds, reorders, hides and edits them; each has a layout:
 *   text      paragraphs (+ items as a checklist)          timeline  items as dated steps (education…)
 *   cards     items as cards with bullet lines (jobs…)       chips     item titles as tags (skills, countries…)
 *   list      items as label → value rows (family…)          quotes    item titles as large quotes
 *   gallery   the photos below                               contact   the contacts below
 */
export const BIO_LAYOUTS = ['text', 'timeline', 'cards', 'chips', 'list', 'quotes', 'gallery', 'contact'] as const
export const CONTACT_KINDS = ['email', 'telegram', 'phone', 'whatsapp', 'website'] as const

const item: Field[] = [
  localizedText('title', 'Title'),
  localizedText('meta', 'Detail (period, place, value…)'),
  localizedText('text', 'Text (one bullet per line)', { textarea: true }),
]

export const Biography: GlobalConfig = {
  slug: 'biography',
  label: 'Biography',
  admin: { group: 'Content' },
  access: { read: anyone, update: roles('editor') },
  fields: [
    { name: 'enabled', type: 'checkbox', defaultValue: false, admin: { description: 'Show the page (and its link in the menu)' } },
    { type: 'row', fields: [
      { name: 'name', type: 'text', admin: { width: '50%', description: 'Professional name (e.g. AVIT BURUNDI)' } },
      { name: 'fullName', type: 'text', admin: { width: '50%' } },
    ] },
    { name: 'photo', type: 'upload', relationTo: 'media' },
    localizedText('headline', 'Headline (under the name)'),
    localizedText('intro', 'Introduction', { textarea: true }),
    {
      name: 'facts', type: 'array', admin: { description: 'Short facts next to the photo (born, country…)' },
      fields: [localizedText('label', 'Label'), localizedText('value', 'Value')],
    },
    {
      name: 'sections', type: 'array',
      fields: [
        { type: 'row', fields: [
          { name: 'slug', type: 'text', required: true, admin: { width: '30%', description: 'Anchor in the address (#education)' } },
          { name: 'layout', type: 'select', required: true, defaultValue: 'text', options: BIO_LAYOUTS.map((v) => ({ label: v, value: v })), admin: { width: '30%' } },
          { name: 'visible', type: 'checkbox', defaultValue: true, admin: { width: '20%' } },
        ] },
        localizedText('title', 'Title'),
        localizedText('body', 'Text (blank line = new paragraph)', { textarea: true }),
        { name: 'items', type: 'array', fields: item },
      ],
    },
    {
      name: 'photos', type: 'array', admin: { description: 'Photos for a “gallery” section' },
      fields: [{ name: 'image', type: 'upload', relationTo: 'media', required: true }, localizedText('caption', 'Caption')],
    },
    {
      name: 'contacts', type: 'array', admin: { description: 'Shown in a “contact” section, each as a link' },
      fields: [{ type: 'row', fields: [
        { name: 'kind', type: 'select', required: true, defaultValue: 'email', options: CONTACT_KINDS.map((v) => ({ label: v, value: v })), admin: { width: '20%' } },
        { name: 'label', type: 'text', admin: { width: '35%', description: 'e.g. Lumitel Burundi' } },
        { name: 'value', type: 'text', required: true, admin: { width: '45%' } },
      ] }],
    },
  ],
}
