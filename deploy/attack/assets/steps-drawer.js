/* 「攻击步骤」抽屉。
 *
 * 为什么放右下角：演示时讲稿和页面要来回切，步骤得随手能翻出来；
 * 但又不能挡住页面本身，所以收起来只有一个按钮。
 *
 * 数据来自 build_scenes.py 生成的 /attack/assets/steps-data.js，
 * 和知识点页「步骤」那一段同源，不会两处对不上。
 */
(function () {
  var COPY_ICON = '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="11" height="11" rx="2"></rect><path d="M5 15V5a2 2 0 0 1 2-2h8"></path></svg>';
  var CHECK_ICON = '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6L9 17l-5-5"></path></svg>';
  // 真站点上页面路径不是 /attack/<层>/<id>/，由页面先写好 window.RANGE_LEVEL
  var LEVEL = window.RANGE_LEVEL || (function () {
    var m = location.pathname.match(/\/attack\/(?:browser|gateway|app|data|ops)\/([a-z0-9-]+)\//);
    return m ? m[1] : '';
  })();
  var ATTACK = window.RANGE_STEPS || {};
  var DEFENSE = window.RANGE_DEFENSE || {};
  var NAME = (window.RANGE_NAMES || {})[LEVEL] || '';
  if (!LEVEL) { return; }

  var style = document.createElement('style');
  style.textContent = [
    '.steps-open{position:fixed;right:18px;bottom:74px;z-index:60;}',
    '.steps-open.defense{bottom:122px;}',
    '.steps-open{background:#0b0c0a;color:#cfd6e4;border:1px solid #3a3f34;border-radius:8px;',
    'padding:10px 16px;font:14px/1 "Segoe UI","Microsoft YaHei",system-ui,sans-serif;cursor:pointer;}',
    '.steps-open:hover{border-color:#7bd88f;color:#7bd88f;}',
    '.steps-mask{position:fixed;inset:0;background:rgba(0,0,0,.35);z-index:69;display:none;}',
    '.steps-mask.on{display:block;}',
    '.steps-drawer{--accent:#e06c75;position:fixed;top:0;right:0;height:100%;width:min(460px,92vw);',
    'background:#0b0c0a;border-left:1px solid #2a2e26;z-index:70;overflow-y:auto;overflow-x:hidden;',
    'transform:translateX(100%);transition:transform .18s ease;padding:20px 22px 40px;',
    'font:14px/1.75 "Segoe UI","Microsoft YaHei",system-ui,sans-serif;color:#cfd6e4;}',
    '.steps-drawer.defense{--accent:#5b9ae8;}',
    '.steps-drawer.on{transform:none;}',
    '.steps-drawer h2{margin:0 0 4px;font-size:18px;color:#e8ecf3;font-weight:600;}',
    '.steps-drawer .close{position:absolute;top:16px;right:18px;background:none;border:0;',
    'color:#8b9285;font-size:20px;line-height:1;cursor:pointer;}',
    '.steps-drawer .step{display:flex;gap:12px;padding:14px 0;border-top:1px solid #22271f;}',
    '.steps-drawer .n{color:var(--accent);font:12px/1.6 Consolas,monospace;min-width:22px;}',
    '.steps-drawer .l{color:#e8ecf3;font-weight:600;margin-bottom:4px;}',
    '.steps-drawer p{margin:0;color:#aab4c0;font-size:13px;white-space:pre-line;overflow-wrap:anywhere;word-break:break-word;}',
    '.steps-drawer .note{margin:8px 0 0;color:#8f9aa6;font-size:13px;overflow-wrap:anywhere;word-break:break-word;}',
    '.steps-drawer .note:before{content:"说明：";color:var(--accent);}',
    '.steps-drawer .lines{margin:8px 0 0;padding:0 0 0 18px;color:#aab4c0;font-size:13px;line-height:1.8;overflow-wrap:anywhere;word-break:break-word;}',
    '.steps-drawer .lines li{margin:4px 0;}',
    '.steps-drawer .hot{color:#e06c75;font-weight:600;}',
    '.steps-drawer pre .hot{color:#e06c75;}',
    '.steps-drawer.defense .hot{color:#5b9ae8;}',
    '.steps-drawer.defense pre .hot{color:#5b9ae8;}',
    '.steps-drawer .keys{margin:6px 0 0;padding:0 0 0 20px;color:#c2cbd6;font-size:13px;line-height:1.8;overflow-wrap:anywhere;word-break:break-word;}',
    '.steps-drawer .keys li{margin:2px 0;}',
    '.steps-drawer pre{margin:8px 0 0;padding:10px 12px;background:#11150f;border:1px solid #242a20;',
    'border-radius:8px;color:#dbe4ea;font:12px/1.7 Consolas,"Microsoft YaHei",monospace;',
    'white-space:pre-wrap;overflow-wrap:anywhere;word-break:break-word;max-width:100%;}',
    '.cmdwrap{position:relative;}',
    '.cmdwrap .copybtn{position:absolute;top:4px;right:4px;background:transparent;border:0;',
    'color:#8b96a3;padding:4px;cursor:pointer;border-radius:6px;line-height:0;}',
    '.cmdwrap .copybtn:hover{color:var(--accent);}',
    '.cmdwrap .copybtn.copied{color:var(--accent);}'
  ].join('');
  document.head.appendChild(style);

  var mask = document.createElement('div');
  mask.className = 'steps-mask';

  // 步骤里标红的规则：数据里给 hot / hotcode 两个关键词数组，
  // 正文和说明里出现的词标红，代码里出现这些词的那一行整行标红。
  // 关键词是纯文本，不往数据里掺 HTML，转义之后再做替换。
  function markHot(text, words) {
    var out = escapeHtml(text);
    (words || []).forEach(function (w) {
      if (!w) { return; }
      out = out.split(escapeHtml(w)).join('<span class="hot">' + escapeHtml(w) + '</span>');
    });
    return out;
  }

  function markCode(code, words) {
    return String(code).split('\n').map(function (line) {
      var hit = (words || []).some(function (w) { return w && line.indexOf(w) >= 0; });
      var html = escapeHtml(line);
      return hit ? '<span class="hot">' + html + '</span>' : html;
    }).join('\n');
  }

  var drawer = document.createElement('aside');
  drawer.className = 'steps-drawer';

  function render(mode) {
    drawer.className = 'steps-drawer ' + mode;
    var steps = (mode === 'defense' ? DEFENSE : ATTACK)[LEVEL] || [];
    var title = NAME + (mode === 'defense' ? '的防守步骤' : '的攻击步骤');
    var html = '<button type="button" class="close" aria-label="关闭">×</button>'
      + '<h2>' + escapeHtml(title) + '</h2>';
    steps.forEach(function (s, i) {
      html += '<div class="step"><span class="n">' + String(i + 1).padStart(2, '0') + '</span>'
        + '<div><div class="l">' + escapeHtml(s.label) + '</div>'
        + '<p>' + markHot(s.does, s.hot)
        + (s.why ? '。' + markHot(s.why, s.hot) : '') + '</p>'
        + (s.url
        ? '<div class="cmdwrap"><button class="copybtn" type="button" title="复制">'
          + COPY_ICON + '</button><pre>' + markHot(s.url, s.hot) + '</pre></div>'
        : '')
        + (s.keys ? '<ol class="keys">' + s.keys.map(function (x) {
            return '<li>' + markHot(x, s.hot) + '</li>';
          }).join('') + '</ol>' : '')
        + (s.cmd
        ? '<div class="cmdwrap"><button class="copybtn" type="button" title="复制">'
          + COPY_ICON + '</button><pre>' + markCode(s.cmd, s.hotcode) + '</pre></div>'
        : '')
        + (s.lines ? '<ul class="lines">' + s.lines.map(function (x) {
            return '<li>' + markHot(x, s.hot) + '</li>';
          }).join('') + '</ul>' : '')
        + (s.note ? '<p class="note">' + markHot(s.note, s.hot) + '</p>' : '')
        + '</div></div>';
    });
    drawer.innerHTML = html;
    drawer.setAttribute('aria-label', title);
    drawer.querySelector('.close').addEventListener('click', close);
  }

  function copyText(text) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      return navigator.clipboard.writeText(text);
    }
    return new Promise(function (resolve, reject) {
      var ta = document.createElement('textarea');
      ta.value = text;
      ta.style.position = 'fixed';
      ta.style.opacity = '0';
      document.body.appendChild(ta);
      ta.select();
      try { document.execCommand('copy'); resolve(); } catch (err) { reject(err); }
      document.body.removeChild(ta);
    });
  }

  drawer.addEventListener('click', function (event) {
    var btn = event.target.closest ? event.target.closest('.copybtn') : null;
    if (!btn) { return; }
    var pre = btn.parentNode.querySelector('pre');
    copyText(pre ? pre.textContent : '').then(function () {
      btn.classList.add('copied');
      btn.innerHTML = CHECK_ICON;
      setTimeout(function () {
        btn.classList.remove('copied');
        btn.innerHTML = COPY_ICON;
      }, 3000);
    }).catch(function () {});
  });

  function escapeHtml(text) {
    return String(text == null ? '' : text)
      .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function open(mode) {
    render(mode);
    drawer.classList.add('on');
    mask.classList.add('on');
  }
  function close() {
    drawer.classList.remove('on');
    mask.classList.remove('on');
  }

  function makeFloat(text, mode) {
    var b = document.createElement('button');
    b.type = 'button';
    b.className = 'steps-open' + (mode === 'defense' ? ' defense' : '');
    b.textContent = text;
    b.addEventListener('click', function () { open(mode); });
    document.body.appendChild(b);
  }

  var attackTrigger = document.querySelector('[data-steps-trigger]');
  var defenseTrigger = document.querySelector('[data-defense-trigger]');
  if (attackTrigger) {
    attackTrigger.addEventListener('click', function () { open('attack'); });
  } else {
    makeFloat('攻击步骤', 'attack');
  }
  if (defenseTrigger) {
    defenseTrigger.addEventListener('click', function () { open('defense'); });
  } else {
    makeFloat('防守步骤', 'defense');
  }

  mask.addEventListener('click', close);
  document.addEventListener('keydown', function (e) {
    if (e.key === 'Escape') { close(); }
  });

  document.body.appendChild(mask);
  document.body.appendChild(drawer);
})();
