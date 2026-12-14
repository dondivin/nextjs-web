/*
 * OddsClub service worker — retired.
 * It used to show the website chat's notifications. The chat now lives in the mobile app, so a browser that still has
 * this worker installed gets this version on its next update check: it stops the browser's notifications for the site
 * (the push subscription is cancelled, so the server stops sending to it) and then removes itself.
 */
self.addEventListener('install', () => self.skipWaiting())
self.addEventListener('activate', (e) => {
  e.waitUntil((async () => {
    try {
      const sub = await self.registration.pushManager.getSubscription()
      if (sub) await sub.unsubscribe()
    } catch (err) { /* nothing to cancel */ }
    await self.registration.unregister()
  })())
})
