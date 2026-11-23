/* 点「进入演示页」时问一句：是否重置靶场环境。
 *
 * 为什么在这时候问：演示页看到的是这一关的起点状态，上一关留下的数据、
 * 网关补丁、改过的代码都会影响结果，先重置再进最省事。
 *
 * 选「否」就直接进演示页；选「是」先跑 /reset，成功后再进。
 */
(function () {
  var CONTROL = 'http://127.0.0.1:18082';
  var LEVEL = (function () {
    var m = location.pathname.match(/\/attack\/(?:browser|gateway|app|data|ops)\/([a-z0-9-]+)\//);
    return m ? m[1] : '';
  })();
  if (!LEVEL) { return; }

  var demoLink = document.getElementById('enterDemo');
  if (!demoLink) { return; }
  var demoUrl = demoLink.getAttribute('href');

  var style = document.createElement('style');
  style.textContent = [
    '.reset-ask-mask{position:fixed;inset:0;background:rgba(0,0,0,.45);z-index:80;',
    'display:flex;align-items:center;justify-content:center;}',
    '.reset-ask{background:#12140f;border:1px solid #2a2e26;border-radius:16px;',
    'padding:26px 30px;min-width:360px;max-width:520px;color:#cfd6e4;',
    'font:15px/1.7 "Segoe UI","Microsoft YaHei",system-ui,sans-serif;}',
    '.reset-ask h2{margin:0 0 8px;font-size:19px;color:#e8ecf3;font-weight:600;}',
    '.reset-ask p{margin:0 0 20px;color:#9aa48f;}',
    '.reset-ask .btns{display:flex;gap:12px;justify-content:flex-end;}',
    '.reset-ask button{font:inherit;padding:9px 22px;border-radius:999px;cursor:pointer;',
    'border:1px solid #3a3f34;background:#0b0c0a;color:#cfd6e4;}',
    '.reset-ask button.yes{border-color:#7bd88f;color:#7bd88f;}',
    '.reset-ask button:disabled{opacity:.55;cursor:default;}'
  ].join('');
  document.head.appendChild(style);

  function ask(onYes, onNo) {
    var mask = document.createElement('div');
    mask.className = 'reset-ask-mask';
    mask.innerHTML = '<div class="reset-ask">'
      + '<h2>是否重置靶场环境？</h2>'
      + '<p id="resetAskMsg">重置会把这一关恢复到起点；不重置就直接进演示页。</p>'
      + '<div class="btns"><button type="button" class="no">否</button>'
      + '<button type="button" class="yes">是</button></div>'
      + '</div>';
    document.body.appendChild(mask);

    var msg = mask.querySelector('#resetAskMsg');
    var yes = mask.querySelector('.yes');
    var no = mask.querySelector('.no');

    no.addEventListener('click', function () {
      mask.remove();
      onNo();
    });

    yes.addEventListener('click', function () {
      yes.disabled = true;
      no.disabled = true;
      mask.remove();
      var ui = window.RangeProgress
        ? window.RangeProgress.start('正在重置靶场环境', '还原代码、重建演示站、清空演示数据', 'green')
        : null;
      reset().then(function () {
        if (ui) { ui.done('环境已重置'); }
        setTimeout(onYes, 1200);
      }).catch(function (err) {
        if (ui) { ui.fail('重置失败：' + err.message); }
      });
    });
  }

  function getToken(force) {
    return fetch('/attack/control-token.json?t=' + Date.now(), { cache: 'no-store' })
      .then(function (response) {
        if (!response.ok) { throw new Error('演示服务没起'); }
        return response.json();
      })
      .then(function (data) { return data.token; });
  }

  function post(token) {
    return fetch(CONTROL + '/reset', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Control-Token': token },
      body: JSON.stringify({ level: LEVEL })
    });
  }

  function reset() {
    return getToken()
      .then(function (token) { return post(token); })
      .then(function (response) {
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
      });
  }

  demoLink.addEventListener('click', function (event) {
    event.preventDefault();
    ask(function () { location.href = demoUrl; }, function () { location.href = demoUrl; });
  });
})();
