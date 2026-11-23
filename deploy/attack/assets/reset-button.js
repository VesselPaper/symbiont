/* 「重置靶场环境」按钮。
 *
 * 为什么放在一个共用文件里：知识点页、演示页、两个入口页都要有同一个按钮，
 * 各写一份迟早出现有的页面能重置、有的不能。
 *
 * 为什么不自动触发：讲解中途重置会清掉数据、打断正在进行的演示；只在人点的时候发生。
 *
 * 重置动作本身不在这里：按钮只调演示服务的 /reset，那个接口再去跑 scripts/range_reset.ps1，
 * 和双击「双击重置靶场.bat」走同一套动作。
 */
(function () {
  var CONTROL = 'http://127.0.0.1:18082';
  var TOKEN = null;
  var busy = false;

  // 当前页面对应哪一关。重置要按关打「未修」补丁，所以得把 id 带上去。
  // 入口页和攻击链没有关卡，传空字符串，只做还原。
  var LEVEL = (function () {
    var m = location.pathname.match(/\/attack\/(?:browser|gateway|app|data|ops)\/([a-z0-9-]+)\//);
    return m ? m[1] : '';
  })();

  var style = document.createElement('style');
  style.textContent = [
    '.reset-range{position:fixed;right:18px;bottom:18px;z-index:60;text-align:right;}',
    '.reset-range-btn{background:#0b0c0a;color:#cfd6e4;border:1px solid #3a3f34;border-radius:8px;',
    'padding:10px 16px;font:14px/1 "Segoe UI","Microsoft YaHei",system-ui,sans-serif;cursor:pointer;}',
    '.reset-range-btn:hover{border-color:#7bd88f;color:#7bd88f;}',
    '.reset-range-btn[disabled]{opacity:.55;cursor:default;}',
    '.reset-range-note{margin-top:8px;font:12px/1.6 "Segoe UI","Microsoft YaHei",system-ui,sans-serif;',
    'color:#9aa48f;max-width:280px;}',
    '.reset-range-note.ok{color:#7bd88f;}',
    '.reset-range-note.bad{color:#e06c75;}'
  ].join('');
  document.head.appendChild(style);

  var wrap = document.createElement('div');
  wrap.className = 'reset-range';

  var btn = document.createElement('button');
  btn.type = 'button';
  btn.className = 'reset-range-btn';
  btn.textContent = '重置靶场环境';

  var note = document.createElement('div');
  note.className = 'reset-range-note';

  wrap.appendChild(btn);
  wrap.appendChild(note);
  document.body.appendChild(wrap);

  var hideTimer = null;

  function say(text, kind, autoHide) {
    note.className = 'reset-range-note' + (kind ? ' ' + kind : '');
    note.textContent = text;
    if (hideTimer) { clearTimeout(hideTimer); hideTimer = null; }
    if (autoHide) {
      hideTimer = setTimeout(function () { note.textContent = ''; }, 6000);
    }
  }

  // 控制令牌由演示服务启动时写到 /attack/control-token.json，同源取。
  function getToken(force) {
    if (TOKEN && !force) { return Promise.resolve(TOKEN); }
    return fetch('/attack/control-token.json?t=' + Date.now(), { cache: 'no-store' })
      .then(function (response) {
        if (!response.ok) { throw new Error('控制服务未启动，请先运行「打开靶场.bat」'); }
        return response.json();
      })
      .then(function (data) {
        TOKEN = data.token;
        return TOKEN;
      });
  }

  function post(token) {
    return fetch(CONTROL + '/reset', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Control-Token': token },
      body: JSON.stringify({ level: LEVEL })
    });
  }

  btn.addEventListener('click', function () {
    if (busy) { return; }
    busy = true;
    btn.disabled = true;
    btn.textContent = '重置中…';
    say('正在重建靶标、还原网关配置', '');
    var ui = window.RangeProgress
      ? window.RangeProgress.start('正在重置靶场环境', '还原代码、重建演示站、清空演示数据', 'green')
      : null;

    getToken(false)
      .then(function (token) { return post(token); })
      .then(function (response) {
        // 演示服务重启会换 token，页面还拿着旧的：取一次新的再试
        if (response.status !== 403) { return response; }
        return getToken(true).then(post);
      })
      .then(function (response) {
        return response.json().then(function (data) {
          if (!response.ok || !data.ok) {
            throw new Error(data.output || ('HTTP ' + response.status));
          }
          return data;
        });
      })
      .then(function (data) {
        var secs = data.ms ? (data.ms / 1000).toFixed(1) + ' 秒' : '';
        say('环境已重置' + (secs ? '（' + secs + '）' : ''), 'ok', true);
        if (ui) { ui.done('环境已重置'); }
      })
      .catch(function (err) {
        say('重置失败：' + err.message, 'bad', false);
        if (ui) { ui.fail('重置失败：' + err.message); }
      })
      .then(function () {
        busy = false;
        btn.disabled = false;
        btn.textContent = '重置靶场环境';
      });
  });
})();
