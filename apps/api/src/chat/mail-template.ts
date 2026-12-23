/*
 * The one look of every email TalkBie sends (sign-in code, new sign-in, two-step reset): the logo and the name at the
 * top, a white card with the title, the text, the code in big digits and one green button, then a quiet footer. Built
 * with tables and inline styles, so Gmail, Outlook and phone mail apps all show it the same; the plain text stays as
 * the alternative for apps that don't show HTML.
 *
 * The logo travels inside the email (an inline picture, "cid:"), so it shows without loading anything from the site.
 * mail-logo.ts holds the app's mark (assets/brand/talkbie_mark.png, white) coloured in the brand green, 136 × 120.
 * The colours are the app's own green on sand (the "meadow" theme).
 */
import { MAIL_LOGO_PNG } from './mail-logo'

const C = { ground: '#F7F3EC', card: '#FFFFFF', soft: '#EFE9DF', ink: '#1E261C', inkSoft: '#5B6657', action: '#1F7A3D', line: '#E7E1D6' }
const FONT = "-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif"
const LOGO_CID = 'talkbie-logo'

export type MailAttachment = { filename: string; content: Buffer; cid: string; contentType: string }

/** The logo picture (made once). */
let logo: Buffer | undefined
const logoFile = (): Buffer => (logo ||= Buffer.from(MAIL_LOGO_PNG, 'base64'))

const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')
const para = (s: string, color = C.ink, size = 16) =>
  `<p style="margin:0 0 16px;font-family:${FONT};font-size:${size}px;line-height:1.55;color:${color};">${esc(s).replace(/\n/g, '<br>')}</p>`

export type MailLayout = {
  /** the big line on the card ("Your sign-in code") */
  title: string
  /** paragraphs above the code / button */
  intro: string[]
  /** the sign-in code, shown in big spaced digits */
  code?: string
  /** one action: a green button */
  button?: { label: string; url: string; hint?: string }
  /** quieter paragraphs under it ("works for 10 minutes", "if it wasn't you") */
  after?: string[]
  /** the footer line ("Sent by TalkBie to …") */
  footer: string
  /** a short hidden preview line for the inbox list */
  preheader?: string
  /** right to left (Arabic…) */
  rtl?: boolean
}

/** The email's HTML and the logo to attach with it. */
export function mailHtml(m: MailLayout): { html: string; attachments: MailAttachment[] } {
  const file = logoFile()
  const dir = m.rtl ? 'rtl' : 'ltr'
  const align = m.rtl ? 'right' : 'left'
  const mark = file
    ? `<img src="cid:${LOGO_CID}" width="36" height="32" alt="" style="display:block;border:0;outline:none;width:36px;height:32px;">`
    : ''
  const name = `<span style="font-family:${FONT};font-size:22px;font-weight:700;letter-spacing:-0.3px;color:${C.ink};">Talk<span style="color:${C.action};">Bie</span></span>`
  const code = m.code
    ? `<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="margin:4px 0 20px;"><tr><td align="center" style="background:${C.soft};border-radius:14px;padding:18px 12px;">` +
      `<span style="font-family:'SF Mono',Menlo,Consolas,'Courier New',monospace;font-size:34px;font-weight:700;letter-spacing:10px;color:${C.ink};">${esc(m.code)}</span></td></tr></table>`
    : ''
  const button = m.button
    ? `<table role="presentation" cellpadding="0" cellspacing="0" border="0" style="margin:4px 0 12px;"><tr><td align="center" bgcolor="${C.action}" style="border-radius:999px;">` +
      `<a href="${esc(m.button.url)}" style="display:inline-block;padding:14px 28px;font-family:${FONT};font-size:16px;font-weight:600;color:#FFFFFF;text-decoration:none;border-radius:999px;">${esc(m.button.label)}</a></td></tr></table>` +
      (m.button.hint ? para(m.button.hint, C.inkSoft, 14) : '')
    : ''
  const after = (m.after || []).length
    ? `<div style="border-top:1px solid ${C.line};margin:8px 0 0;padding-top:18px;">${(m.after || []).map((s) => para(s, C.inkSoft, 14)).join('')}</div>`
    : ''
  const html = `<!DOCTYPE html>
<html lang="${m.rtl ? 'ar' : 'en'}" dir="${dir}">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="light"><title>${esc(m.title)}</title></head>
<body style="margin:0;padding:0;background:${C.ground};">
${m.preheader ? `<div style="display:none;max-height:0;overflow:hidden;opacity:0;">${esc(m.preheader)}</div>` : ''}
<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="background:${C.ground};">
<tr><td align="center" style="padding:32px 16px;">
<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="max-width:520px;" dir="${dir}">
<tr><td style="padding:0 8px 20px;" align="${align}">
<table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr>${mark ? `<td style="padding-${m.rtl ? 'left' : 'right'}:10px;vertical-align:middle;">${mark}</td>` : ''}<td style="vertical-align:middle;">${name}</td></tr></table>
</td></tr>
<tr><td style="background:${C.card};border-radius:20px;padding:32px 28px 16px;" align="${align}">
<h1 style="margin:0 0 14px;font-family:${FONT};font-size:24px;line-height:1.25;font-weight:600;color:${C.ink};">${esc(m.title)}</h1>
${m.intro.map((s) => para(s)).join('')}
${code}
${button}
${after}
</td></tr>
<tr><td style="padding:20px 8px 0;" align="center">
<p style="margin:0;font-family:${FONT};font-size:12px;line-height:1.5;color:${C.inkSoft};">${esc(m.footer)}</p>
</td></tr>
</table>
</td></tr>
</table>
</body>
</html>`
  return { html, attachments: file ? [{ filename: 'talkbie.png', content: file, cid: LOGO_CID, contentType: 'image/png' }] : [] }
}

/** Plain text in paragraphs (blank lines between) → the paragraphs. */
export const paragraphs = (text: string) => text.split(/\n\s*\n/).map((s) => s.trim()).filter(Boolean)
