/* Medição do site (Miguel Nahas / Mesa de Trabalho)
   - Acessos e eventos vão para a tabela site_events no Supabase (sem dados pessoais).
   - Também carrega o Web Analytics da Vercel (ligar em Vercel > projeto miguelnahas > Analytics).
   - Só envia a partir do domínio real; previews, localhost e GitHub Pages ficam de fora.
   - Qualquer window.dataLayer.push({ event: "..." }) do site vira um evento. */
(function () {
  var HOSTS = /^(miguelnahas\.vercel\.app|(www\.)?miguelnahas\.com\.br)$/;
  if (!HOSTS.test(location.hostname)) return;
  var URL = "https://urdgezmqopcvxtaupdgz.supabase.co/rest/v1/site_events";
  var KEY = "sb_publishable_D2Ehp0_ZWu_Gm2UJGitP2A_X01Qs_Xz";
  var sid = "anon";
  try { sid = localStorage.getItem("mn_sid") || (Math.random().toString(36).slice(2) + Date.now().toString(36)); localStorage.setItem("mn_sid", sid); } catch (e) {}
  var q = new URLSearchParams(location.search), first = {};
  ["utm_source", "utm_medium", "utm_campaign"].forEach(function (k) { if (q.get(k)) first[k] = q.get(k).slice(0, 100); });
  try { if (first.utm_source) sessionStorage.setItem("mn_utm", JSON.stringify(first)); else first = JSON.parse(sessionStorage.getItem("mn_utm") || "{}"); } catch (e) {}
  var ref = document.referrer && document.referrer.indexOf(location.origin) !== 0 ? document.referrer.slice(0, 500) : null;
  function where() {
    var h = location.hash.replace(/[?&](email|access_token|refresh_token|token|code)=[^&]*/g, "").replace(/[0-9a-f]{8}-[0-9a-f-]{27}/gi, ":id").split("?")[0];
    return (location.pathname + (h.indexOf("#/") === 0 ? h : "")).slice(0, 300);
  }
  function clean(o) { var out = {}; Object.keys(o || {}).forEach(function (k) { var v = o[k]; if (k === "event" || v == null || /mail|nome|name|telefone|phone|senha|password/i.test(k)) return; out[k] = typeof v === "object" ? JSON.stringify(v).slice(0, 200) : String(v).slice(0, 200); }); return out; }
  function send(ev, props) {
    try {
      fetch(URL, { method: "POST", keepalive: true, headers: { "Content-Type": "application/json", apikey: KEY, Authorization: "Bearer " + KEY, Prefer: "return=minimal" },
        body: JSON.stringify({ event: String(ev).slice(0, 60), path: where(), props: clean(props), session_id: sid, referrer: ref, utm_source: first.utm_source || null, utm_medium: first.utm_medium || null, utm_campaign: first.utm_campaign || null }) }).catch(function () {});
    } catch (e) {}
    try { if (window.va) window.va("event", { name: String(ev).slice(0, 60) }); } catch (e) {}
  }
  window.mnTrack = send;
  window.dataLayer = window.dataLayer || [];
  var push = window.dataLayer.push.bind(window.dataLayer);
  window.dataLayer.push = function (o) { if (o && o.event) send(o.event, o); return push.apply(null, arguments); };
  send("page_view", { title: document.title.slice(0, 120) });
  var lastView = where();
  window.addEventListener("hashchange", function () { var w = where(); if (w !== lastView) { lastView = w; send("app_view", {}); } });
  window.va = window.va || function () { (window.vaq = window.vaq || []).push(arguments); };
  var s = document.createElement("script"); s.defer = true; s.src = "/_vercel/insights/script.js"; document.head.appendChild(s);
})();
