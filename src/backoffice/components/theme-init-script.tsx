'use client'
import { useRef } from 'react'
import { useServerInsertedHTML } from 'next/navigation'
import { themeInitScript } from '@/backoffice/lib/theme-script'

/**
 * Sets light / dark before the first paint (no flash). Inserted into the server HTML only, once: a plain <script> in the
 * layout made React warn "Encountered a script tag while rendering React component" whenever the layout re-rendered in
 * the browser (hot reload, navigation). The class it sets on <html> stays for the whole visit; ThemeProvider takes over.
 * (Next.js guide "Preventing flash before hydration" → Themes.)
 */
export function ThemeInitScript() {
  const done = useRef(false)
  useServerInsertedHTML(() => {
    if (done.current) return null
    done.current = true
    return <script dangerouslySetInnerHTML={{ __html: themeInitScript }} />
  })
  return null
}
