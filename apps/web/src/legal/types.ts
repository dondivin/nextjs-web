/*
 * The legal pages (/<locale>/privacy, /<locale>/delete-account). Text in the strings: **bold**, [words](https://… or
 * /path), and {app}, {who}, {address}, {contact}, {deleteUrl}, {privacyUrl}…, filled in by legal-page.tsx (valuesFor).
 */
export type Block =
  | { p: string }
  | { list: string[] }
  | { table: { head: [string, string, string]; rows: [string, string, string][] } }
  | { steps: string[] }

export type LegalSection = { id: string; title: string; blocks: Block[] }

export type LegalDoc = {
  title: string
  description: string
  updated: string
  short: { title: string; lines: string[] } | null
  contents: string | null   // the title of the table of contents (null: none)
  sections: LegalSection[]
}
