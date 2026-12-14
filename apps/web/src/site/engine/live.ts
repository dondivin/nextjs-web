import type { EngineConfig } from '@oddsclub/shared/engine-types'

/**
 * Live scores for the website: listens to the server's live feed (GET /chat-api/stream, Server-Sent Events) and passes
 * on the board's match list each time it changes (`matches` events: scores, minutes, odds, matches added or removed).
 *
 * The website's chat is closed (it lives in the mobile app), so this reads nothing else from the feed. The first match
 * list comes with the page (cfg.matches); this only keeps it up to date. If the feed drops, it reconnects by itself.
 */
export function connectLive(cfg: EngineConfig, onMatches: (list: unknown[]) => void) {
  if (typeof EventSource === 'undefined') return
  const url = (cfg.apiBase || '/chat-api') + '/stream?locale=' + encodeURIComponent(cfg.locale)
  let es: EventSource | null = null
  let retry: ReturnType<typeof setTimeout> | undefined

  function open() {
    clearTimeout(retry)
    try {
      es = new EventSource(url)
    } catch {
      retry = setTimeout(open, 10_000)
      return
    }
    es.onmessage = (e) => {
      let d: { type?: string; matches?: unknown[] }
      try {
        d = JSON.parse(e.data)
      } catch {
        return
      }
      if (d.type === 'matches') onMatches(d.matches || [])
    }
    // the browser retries a dropped feed itself; closed for good (server error) → try again a little later
    es.onerror = () => {
      if (es && es.readyState === 2) {
        es = null
        retry = setTimeout(open, 5_000)
      }
    }
  }
  open()
}
