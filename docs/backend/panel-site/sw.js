/* D278: shows the notifications of new notes and opens the page they are about. It keeps no files and touches no requests. */
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));
self.addEventListener('push', (e) => {
  let d = {};
  try { d = e.data.json(); } catch { /* shown with the words below */ }
  e.waitUntil(self.registration.showNotification(d.title || 'لوحة وقار', {
    body: d.body || 'وصلت ملاحظة جديدة', icon: '/icon-192.png', lang: 'ar', dir: 'rtl', tag: d.tag, data: { url: d.url || '/#notes' },
  }));
});
self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  const to = new URL((e.notification.data || {}).url || '/#notes', self.location.origin);
  if (to.origin !== self.location.origin) return;
  e.waitUntil((async () => {
    const open = (await self.clients.matchAll({ type: 'window', includeUncontrolled: true })).find((c) => new URL(c.url).pathname === to.pathname);
    if (!open) return self.clients.openWindow(to.href);
    await open.focus();
    open.postMessage({ waqar: 'open', url: to.pathname + to.hash });
  })());
});
