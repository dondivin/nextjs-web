/*
 * The maps of the app: the picture of a place in a chat, and the page where one is picked. A map is made of square pictures
 * ("tiles") that each phone loads from a map service itself, like the GIFs: this server never learns which place somebody
 * looks at, also in an encrypted chat. It only says which service, so another one needs no new version of the app.
 *
 * Without MAP_TILES_URL: OpenStreetMap's own servers. Their rules (operations.osmfoundation.org/policies/tiles): the credit is
 * always on the map, the app says its name, a tile is kept at least 7 days, only what is on the screen is loaded. They promise
 * nothing and may stop an app that loads a lot: a service with a plan is better once many people use this.
 */
const OSM = { url: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', credit: '© OpenStreetMap contributors', zoom: 19 }

/** for the app's GET /chat-api/config; null: no maps (MAP_TILES_URL=off) */
export function mapConfig(env: Record<string, string | undefined> = process.env) {
  const url = (env.MAP_TILES_URL || '').trim()
  if (url.toLowerCase() === 'off') return null
  if (!url) return OSM
  if (!/^https:\/\/[^\s]{5,500}$/.test(url) || !['{z}', '{x}', '{y}'].every((k) => url.includes(k))) {
    console.error('[maps] MAP_TILES_URL needs https and {z}, {x}, {y}: OpenStreetMap is used instead')
    return OSM
  }
  const zoom = Number(env.MAP_TILES_ZOOM)
  // (every service is made from OpenStreetMap or asks for its own name: never a map without a credit)
  return { url, credit: (env.MAP_TILES_CREDIT || '').trim().slice(0, 120) || OSM.credit, zoom: Number.isInteger(zoom) && zoom >= 10 && zoom <= 22 ? zoom : OSM.zoom }
}
