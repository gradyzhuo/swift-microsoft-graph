// Language switch and table-of-contents highlight for the landing page.
//
// Without JavaScript the page still works: the markup ships in English
// (`<html data-lang="en">`).
(function () {
  var root = document.documentElement;
  root.classList.add('js');

  // ---- Language ------------------------------------------------------------
  // Priority: ?lang=… in the URL, then the visitor's last choice, then English.
  // There is deliberately no browser-language detection: English is the default.
  var LANGS = { en: 'en', zh: 'zh-Hant' };
  var STORAGE_KEY = 'swift-microsoft-graph.lang';

  function readStored() {
    try { return window.localStorage.getItem(STORAGE_KEY); } catch (e) { return null; }
  }
  function writeStored(key) {
    try { window.localStorage.setItem(STORAGE_KEY, key); } catch (e) { /* private mode etc. */ }
  }

  function applyLang(key) {
    if (!LANGS[key]) key = 'en';
    root.setAttribute('data-lang', key);
    root.setAttribute('lang', LANGS[key]);
    document.querySelectorAll('[data-lang-switch]').forEach(function (button) {
      button.setAttribute('aria-pressed', String(button.getAttribute('data-lang-switch') === key));
    });
    return key;
  }

  var fromQuery = new URLSearchParams(window.location.search).get('lang');
  var initial = applyLang(fromQuery || readStored() || 'en');
  if (fromQuery) writeStored(initial);

  document.querySelectorAll('[data-lang-switch]').forEach(function (button) {
    button.addEventListener('click', function () {
      writeStored(applyLang(button.getAttribute('data-lang-switch')));
    });
  });

  // ---- Table of contents: highlight the section in view ----------------------
  var tocLinks = Array.prototype.slice.call(document.querySelectorAll('.toc a[href^="#"]'));
  if (tocLinks.length === 0 || !('IntersectionObserver' in window)) return;

  var linkFor = {};
  var sections = [];
  tocLinks.forEach(function (link) {
    var section = document.getElementById(link.getAttribute('href').slice(1));
    if (section) {
      linkFor[section.id] = link;
      sections.push(section);
    }
  });

  var visible = {};
  function markCurrent() {
    // The topmost section that is currently in the reading band wins.
    var current = null;
    for (var i = 0; i < sections.length; i++) {
      if (visible[sections[i].id]) { current = sections[i].id; break; }
    }
    if (!current) return; // between sections: keep the last highlight
    tocLinks.forEach(function (link) { link.removeAttribute('aria-current'); });
    linkFor[current].setAttribute('aria-current', 'true');
  }

  // The reading band is the upper part of the viewport, just below the top bar.
  var observer = new IntersectionObserver(function (entries) {
    entries.forEach(function (entry) { visible[entry.target.id] = entry.isIntersecting; });
    markCurrent();
  }, { rootMargin: '-72px 0px -55% 0px' });
  sections.forEach(function (section) { observer.observe(section); });
})();
