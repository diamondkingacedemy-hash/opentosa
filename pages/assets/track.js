/* OpenToSA funnel tracking: first-party, no cookies, no personal data.
   Logs page views and funnel steps to Supabase table opentosa_events.
   window.otsTrack(type, data) logs a named step. */
(function () {
  var URL = 'https://ezyysveycgvoyfxyxked.supabase.co/rest/v1/opentosa_events';
  var KEY = 'sb_publishable_snuZt-I9KrzTZ1m1Ph1h6A_liKovJKI';
  var q = new URLSearchParams(location.search), s = sessionStorage;
  ['utm_source', 'utm_medium', 'utm_campaign'].forEach(function (k) { if (q.get(k)) s.setItem('ots_' + k, q.get(k).slice(0, 80)); });
  if (!s.getItem('ots_sid')) s.setItem('ots_sid', Math.random().toString(36).slice(2, 12));
  // Creator (Whop affiliate) code from ?a=, kept 30 days like Whop's own cookie.
  try {
    var aff = q.get('a');
    if (aff && /^[A-Za-z0-9_.-]{1,40}$/.test(aff)) localStorage.setItem('ots_aff', JSON.stringify({ c: aff, t: Date.now() }));
  } catch (e) {}
  var ref = document.referrer && document.referrer.indexOf(location.host) === -1 ? document.referrer.slice(0, 300) : null;
  if (ref && !s.getItem('ots_ref')) s.setItem('ots_ref', ref);
  function affCode() {
    try {
      var v = JSON.parse(localStorage.getItem('ots_aff') || 'null');
      return v && Date.now() - v.t < 30 * 864e5 ? v.c : null;
    } catch (e) { return null; }
  }
  window.otsAff = affCode;
  function send(type, data) {
    try {
      fetch(URL, {
        method: 'POST', keepalive: true,
        headers: { apikey: KEY, 'Content-Type': 'application/json', Prefer: 'return=minimal' },
        body: JSON.stringify({ type: type, page: location.pathname.slice(0, 200), ref: s.getItem('ots_ref'),
          utm_source: s.getItem('ots_utm_source'), utm_medium: s.getItem('ots_utm_medium'), utm_campaign: s.getItem('ots_utm_campaign'),
          sid: s.getItem('ots_sid'), data: data || null, aff: affCode() })
      }).catch(function () {});
    } catch (e) {}
  }
  window.otsTrack = send;
  send('pageview');
  document.addEventListener('click', function (e) {
    var a = e.target.closest && e.target.closest('a[href]');
    if (a && /\/course\/order\/?$|order\/$/.test(a.getAttribute('href'))) send('buy_click', { text: (a.textContent || '').trim().slice(0, 60) });
  });
})();
