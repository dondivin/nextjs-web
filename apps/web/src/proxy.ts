import { NextResponse, type NextRequest } from 'next/server'

/** Passes the locale from the URL (/en, /fr…) to the root layout so <html lang> is right on the server. */
export function proxy(request: NextRequest) {
  const seg = request.nextUrl.pathname.split('/')[1] || ''
  const headers = new Headers(request.headers)
  if (/^[a-z]{2,3}(-[a-z0-9]{2,8})?$/.test(seg)) headers.set('x-oc-locale', seg)
  return NextResponse.next({ request: { headers } })
}

export const config = {
  // not the paths forwarded to the API (src/app/(forward)): they go through untouched, uploads and the live feed included
  matcher: ['/((?!api|chat-api|match-api|brand|admin|_next|favicon.ico|.*\\..*).*)'],
}
