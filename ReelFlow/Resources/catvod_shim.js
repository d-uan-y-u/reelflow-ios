// 猫源 JS 兼容层（注入到 JavaScriptCore 全局）：request / md5 / base64 / joinUrl / pd / pdfh / pdfa / pdfna / pdfl
var __api = '';

function request(url, options) { return __bridge.__nativeRequest(url, JSON.stringify(options || {})); }
function req(url, options) { return request(url, options); }
function fetch(url, options) { return request(url, options); }
function md5(x) { return __bridge.md5X(String(x)); }
function base64Encode(x) { return __bridge.base64Encode(String(x)); }
function base64Decode(x) {
  try { return decodeURIComponent(escape(atob(String(x)))); } catch (e) { return atob(String(x)); }
}
function joinUrl(base, url) {
  if (!url) return '';
  if (/^https?:\/\//i.test(url)) return url;
  if (url.indexOf('/') === 0) {
    var m = String(base).match(/^(https?:\/\/[^\/]+)/i);
    return (m ? m[1] : base) + url;
  }
  return String(base).replace(/\/+$/, '') + '/' + String(url).replace(/^\.?\//, '');
}
function pd(s) {
  if (!s) return '';
  var m = String(s).match(/url\s*:\s*['"]([^'"]+)['"]/);
  return m ? m[1] : String(s);
}

// ---- 轻量 HTML 选择器（供 pdfh / pdfa / pdfna 使用）----
// 支持：tag / .class / #id / [attr] / [attr=val] / 组合，以及 ;attr 取属性；链式选择用 &&
function __entities(s) {
  return String(s)
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&nbsp;/g, ' ')
    .replace(/&#(\d+);/g, function (_, n) { return String.fromCharCode(+n); });
}
function __stripTags(s) {
  return __entities(String(s).replace(/<script[\s\S]*?<\/script>/gi, '').replace(/<style[\s\S]*?<\/style>/gi, '').replace(/<[^>]+>/g, '')).replace(/\s+/g, ' ').trim();
}
function __parseSel(sel) {
  sel = String(sel || '').trim().split(';')[0].trim();
  var m = sel.match(/^([a-zA-Z0-9]*)?((?:\.[\w\-]+|#[\w\-]+|\[[^\]]+\])*)$/);
  var tag = (m && m[1]) ? m[1].toLowerCase() : '*';
  var rest = (m && m[2]) ? m[2] : '';
  var cls = [], id = '', attrs = [];
  (rest.match(/\.[\w\-]+/g) || []).forEach(function (c) { cls.push(c.slice(1)); });
  var im = rest.match(/#[\w\-]+/);
  if (im) id = im[0].slice(1);
  (rest.match(/\[[^\]]+\]/g) || []).forEach(function (a) {
    var inner = a.slice(1, -1);
    var eq = inner.indexOf('=');
    if (eq < 0) attrs.push({ k: inner.trim(), v: null });
    else attrs.push({ k: inner.slice(0, eq).trim(), v: inner.slice(eq + 1).trim().replace(/^['"]|['"]$/g, '') });
  });
  return { tag: tag, cls: cls, id: id, attrs: attrs };
}
function __matches(attrsStr, spec) {
  if (spec.id) {
    var idRe = new RegExp('\\bid\\s*=\\s*["\']?' + spec.id.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '["\']?', 'i');
    if (!idRe.test(attrsStr)) return false;
  }
  for (var i = 0; i < spec.cls.length; i++) {
    var c = spec.cls[i].replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    var cRe = new RegExp('\\bclass\\s*=\\s*["\'][^"\']*(?:^|\\s)' + c + '(?:\\s|["\'])', 'i');
    if (!cRe.test(attrsStr)) return false;
  }
  for (var j = 0; j < spec.attrs.length; j++) {
    var a = spec.attrs[j];
    var k = a.k.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    if (a.v === null) {
      if (!new RegExp('\\b' + k + '(?:\\s*=|\\s|>)', 'i').test(attrsStr)) return false;
    } else {
      var v = a.v.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      if (!new RegExp('\\b' + k + '\\s*=\\s*["\']?' + v + '["\']?', 'i').test(attrsStr)) return false;
    }
  }
  return true;
}
function __findAll(html, selector) {
  html = String(html || '');
  var parts = selector.split('&&');
  var attr = (parts[0].split(';')[1] || '').trim();
  var spec = __parseSel(parts[0]);
  var out = [];
  var tagPattern = (spec.tag === '*') ? '[a-zA-Z0-9]+' : spec.tag;
  var re = new RegExp('<' + tagPattern + '\\b([^>]*)>', 'gi');
  var m;
  while ((m = re.exec(html)) !== null) {
    var openStart = m.index, openEnd = re.lastIndex, attrs = m[1];
    if (!__matches(attrs, spec)) continue;
    var tagName = (m[0].match(/^<([a-zA-Z0-9]+)/) || [])[1] || 'div';
    var closeRe = new RegExp('</' + tagName + '\\s*>', 'gi');
    closeRe.lastIndex = openEnd;
    var c = closeRe.exec(html);
    var nextOpen = new RegExp('<' + tagName + '\\b', 'gi');
    nextOpen.lastIndex = openEnd;
    var no = nextOpen.exec(html);
    var end = html.length;
    if (c && (!no || c.index < no.index)) end = c.index;
    else if (no) end = no.index;
    out.push({ match: html.slice(openStart, c && end === c.index ? c.index + c[0].length : end), attrs: attrs, inner: html.slice(openEnd, end) });
    if (out.length >= 500) break;
    re.lastIndex = openEnd;
  }
  if (out.length === 0 && spec.tag === '*') {
    var re2 = /<([a-zA-Z0-9]+)\b([^>]*)>/g, m2;
    while ((m2 = re2.exec(html)) !== null) {
      if (__matches(m2[2], spec)) out.push({ match: m2[0], attrs: m2[2], inner: '' });
      if (out.length >= 500) break;
    }
  }
  return { items: out, attr: attr, parts: parts };
}
function __pick(item, attr) {
  if (!attr) return __stripTags(item.match);
  var am = new RegExp('\\b' + attr.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '\\s*=\\s*["\']([^"\']*)["\']', 'i').exec(item.attrs);
  if (am) return __entities(am[1]);
  if (attr === 'text') return __stripTags(item.inner);
  if (attr === 'html') return item.match;
  return '';
}
function pdfa(html, selector) {
  var r = __findAll(html, selector);
  if (r.parts.length > 1) {
    var list = [];
    var nextSel = r.parts.slice(1).join('&&') + (r.attr ? ';' + r.attr : '');
    r.items.forEach(function (it) {
      pdfa(it.inner, nextSel).forEach(function (x) { list.push(x); });
    });
    return list;
  }
  return r.items.map(function (it) { return __pick(it, r.attr); }).filter(function (x) { return x !== ''; });
}
function pdfh(html, selector) { var a = pdfa(html, selector); return a.length ? a[0] : ''; }
function pdfna(html, selector) { var r = __findAll(html, selector); return r.items.length ? __pick(r.items[0], r.attr) : ''; }
function pdfl(html, selector, attr) { return pdfa(html, selector + (attr ? ';' + attr : '')); }