// The maps of the app: which service the phones load them from (src/chat/maps.ts), sent with GET /chat-api/config.
import { afterEach, describe, expect, it, vi } from 'vitest'
import { mapConfig } from '@/chat/maps'

const osm = { url: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', credit: '© OpenStreetMap contributors', zoom: 19 }
const own = 'https://maps.example.com/{z}/{x}/{y}{r}.png?key=k'

describe('maps', () => {
  afterEach(() => vi.restoreAllMocks())

  it('are OpenStreetMap’s when nothing is set, and none when off', () => {
    expect(mapConfig({})).toEqual(osm)
    expect(mapConfig({ MAP_TILES_URL: '  ' })).toEqual(osm)
    expect(mapConfig({ MAP_TILES_URL: 'OFF' })).toBeNull()
  })
  it('are those of another service, never without a credit', () => {
    expect(mapConfig({ MAP_TILES_URL: own, MAP_TILES_CREDIT: 'Powered by Example', MAP_TILES_ZOOM: '20' })).toEqual({ url: own, credit: 'Powered by Example', zoom: 20 })
    expect(mapConfig({ MAP_TILES_URL: own, MAP_TILES_ZOOM: '99' })).toEqual({ url: own, credit: osm.credit, zoom: 19 })
  })
  it('an address no map can come from is not sent to the phones', () => {
    const said = vi.spyOn(console, 'error').mockImplementation(() => {})
    for (const url of ['http://maps.example.com/{z}/{x}/{y}.png', 'https://maps.example.com/map.png', 'maps']) expect(mapConfig({ MAP_TILES_URL: url }), url).toEqual(osm)
    expect(said).toHaveBeenCalledTimes(3)
  })
})
