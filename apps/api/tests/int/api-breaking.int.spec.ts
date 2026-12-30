// Which type changes the API check lets through: only those an installed app can't notice.
import { describe, expect, it } from 'vitest'
import { breakingChanges } from '@/api-docs/gen/breaking'

const json = (type: string | string[]) => ({ content: { 'application/json': { schema: { type: 'object', required: ['v'], properties: { v: { type } } } } } })
const spec = (req: string | string[], res: string | string[]) => ({ paths: { '/x': { post: { requestBody: json(req), responses: { '200': json(res) } } } } })
const breaks = (a: ReturnType<typeof spec>, b: ReturnType<typeof spec>) => breakingChanges(a as never, b as never).some((c) => c.breaking)

describe('the API check on types', () => {
  it('an answer may lose a possible type, never get a new one', () => {
    expect(breaks(spec('string', ['boolean', 'number', 'string']), spec('string', ['boolean', 'string']))).toBe(false)
    expect(breaks(spec('string', ['boolean', 'string']), spec('string', ['boolean', 'number', 'string']))).toBe(true)
    expect(breaks(spec('string', 'string'), spec('string', 'number'))).toBe(true)
  })
  it('a request may take one more type, never one less', () => {
    expect(breaks(spec('string', 'string'), spec(['number', 'string'], 'string'))).toBe(false)
    expect(breaks(spec(['number', 'string'], 'string'), spec('string', 'string'))).toBe(true)
  })
})
