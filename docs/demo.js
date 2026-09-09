(function () {
  'use strict';
  var presets = {
    command: { symbol: '⌘', ko: '오른쪽 Command', en: 'Right Command', hintKo: '맥 키보드의 오른쪽 Command를 한영 전용으로.', hintEn: 'Give Right Command a dedicated role on your Mac.' },
    option: { symbol: '⌥', ko: '오른쪽 Option', en: 'Right Option', hintKo: '오른쪽 Option을 한영키로. 외장 키보드는 Mac/Windows 모드에 따라 키가 다를 수 있어요.', hintEn: 'Use Right Option. External keyboards may send different keys in Mac and Windows modes.' },
    caps: { symbol: '⇪', ko: 'Caps Lock', en: 'Caps Lock', hintKo: 'Caps Lock을 한영 전용으로. 이 키의 대문자 잠금 기능은 사용할 수 없어요.', hintEn: 'Make Caps Lock a dedicated toggle. This replaces its capitalization function.' }
  };
  var requested = new URLSearchParams(location.search).get('key');
  var selected = Object.prototype.hasOwnProperty.call(presets, requested) ? requested : 'command';
  var korean = false;
  var demoKey = document.getElementById('demoKey');
  var status = document.getElementById('shareStatus');
  var fallback = document.getElementById('shareFallback');
  var sharing = false;

  function render() {
    var ko = document.documentElement.lang === 'ko';
    var preset = presets[selected];
    document.querySelectorAll('[data-key]').forEach(function (button) {
      button.setAttribute('aria-pressed', String(button.dataset.key === selected));
    });
    demoKey.textContent = preset.symbol;
    demoKey.setAttribute('aria-label', ko ? preset.ko + ' 전환 예시 보기' : 'Preview ' + preset.en + ' switching');
    document.getElementById('demoHint').textContent = ko ? preset.hintKo : preset.hintEn;
    document.getElementById('demoMode').textContent = korean ? '한' : 'EN';
    document.getElementById('demoText').textContent = korean ? '안녕하세요' : 'Hello';
    status.textContent = '';
    fallback.hidden = true;
  }

  document.querySelectorAll('[data-key]').forEach(function (button) {
    button.addEventListener('click', function () {
      selected = button.dataset.key;
      korean = false;
      render();
    });
  });
  demoKey.addEventListener('click', function () { korean = !korean; render(); });
  document.addEventListener('languagechange', render);
  document.getElementById('shareDemo').addEventListener('click', async function () {
    if (sharing) return;
    sharing = true;
    var ko = document.documentElement.lang === 'ko';
    var url = new URL('https://hkc.hulryung.com/');
    url.searchParams.set('key', selected);
    url.searchParams.set('lang', ko ? 'ko' : 'en');
    url.hash = 'try';
    try {
      await navigator.clipboard.writeText(url.href);
      status.textContent = ko ? '링크를 복사했어요. 같은 키 배치의 체험 화면이 열립니다.' : 'Link copied. It opens this key layout preview.';
    } catch (_) {
      fallback.value = url.href;
      fallback.hidden = false;
      fallback.focus();
      fallback.select();
      status.textContent = ko ? '아래 링크를 직접 복사해 주세요.' : 'Please copy the link below.';
    } finally {
      sharing = false;
    }
  });
  render();
})();
