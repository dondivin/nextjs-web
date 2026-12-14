import type { GlobalConfig } from 'payload'
import { roles } from '../access'

/*
 * How the server sends email (sign-in codes, security notices): src/chat/mail.ts. Edited in the back office →
 * Settings → Email (owners only). The password is stored locked with CHAT_MASTER_KEY and never sent to the browser.
 * When the server name is empty here, the SMTP_* lines of the server's .env are used (if any).
 */
export const EmailSettings: GlobalConfig = {
  slug: 'email-settings',
  label: 'Email',
  admin: { group: 'Settings' },
  access: { read: roles('owner'), update: roles('owner') },
  fields: [
    { name: 'enabled', type: 'checkbox', defaultValue: true, admin: { description: 'Off: no email is sent (sign-in codes can then only go to a device already signed in)' } },
    { name: 'host', type: 'text', admin: { description: 'SMTP server, e.g. smtp.gmail.com' } },
    { name: 'port', type: 'number', defaultValue: 587 },
    { name: 'security', type: 'select', defaultValue: 'starttls', options: [{ label: 'STARTTLS (port 587)', value: 'starttls' }, { label: 'SSL / TLS (port 465)', value: 'ssl' }, { label: 'None (not recommended)', value: 'none' }] },
    { name: 'user', type: 'text' },
    { name: 'password', type: 'text', admin: { hidden: true }, access: { read: () => false } },
    { name: 'fromName', type: 'text', admin: { description: 'Shown as the sender, e.g. OddsClub' } },
    { name: 'fromAddress', type: 'email', admin: { description: 'The sender address, e.g. no-reply@yourdomain.com' } },
    { name: 'replyTo', type: 'email' },
    { name: 'lastOkAt', type: 'date', admin: { readOnly: true, description: 'Last email that left' } },
    { name: 'lastError', type: 'text', admin: { readOnly: true } },
    { name: 'lastErrorAt', type: 'date', admin: { readOnly: true } },
  ],
}
