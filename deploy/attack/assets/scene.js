/* 场景页共用的小工具：判定、发请求、日志。
 *
 * 讲解步骤已经写在攻击项页上，演示页只负责把场景演出来，所以这里不再渲染步骤。
 */
var Scene = (function () {
  var LABEL = { '拦住': '拦截', '打穿': '穿透', '待打': '未测试', '同网关栈': '无独立对照' };

  var GATEWAY = 'https://localhost';
  var BASELINE = 'http://localhost:18081';
  var BEFORE_XFF = 'https://localhost:9443';
  var LAB = 'http://127.0.0.1:18090';
  var CONTROL = 'http://127.0.0.1:18082';
  var TOKEN = null;

  function el(id) { return document.getElementById(id); }

  function setVerdict(id, value) {
    var node = el(id);
    if (!node) { return; }
    node.textContent = LABEL[value] || value || '—';
  }

  function log(node, text, kind) {
    var span = document.createElement('div');
    if (kind) { span.className = kind; }
    span.textContent = text;
    node.appendChild(span);
    node.scrollTop = node.scrollHeight;
  }

  function label(value, values) {
    return (values && values[value]) || LABEL[value] || value || '—';
  }

  // 演示页现在不带讲解列表，mark 仍允许调用，避免旧脚本报错
  function init(config) {
    if (!config) { return; }
  }

  function request(url, options) {
    return fetch(url, options).then(function (response) {
      return response.text().then(function (text) {
        return { status: response.status, headers: response.headers, text: text };
      });
    });
  }

  // 控制令牌由控制服务启动时写到 /attack/control-token.json，同源取。
  // 别的站点没有这个同源读权限（靶场站不发 CORS 头），控制服务那边还校验 Origin 和 Host。
  function getToken(force) {
    if (TOKEN && !force) { return Promise.resolve(TOKEN); }
    return fetch('/attack/control-token.json?t=' + Date.now(), { cache: 'no-store' })
      .then(function (response) {
        if (!response.ok) { throw new Error('演示服务没起'); }
        return response.json();
      })
      .then(function (data) {
        TOKEN = data.token;
        return TOKEN;
      });
  }

  var KIND = { req: '请求', res: '响应', cmd: '命令', err: '失败' };

  function renderTranscript(data) {
    var wrap = el('raw');
    var box = el('rawBody');
    if (!wrap || !box) { return; }
    // 不是每个接口都带 transcript（/burst、/probe/rate-bypass、/container），
    // 没带的就别去动面板，否则会把另一个请求刚填好的原始记录盖掉
    if (!data || !('transcript' in data)) { return; }
    var list = data.transcript || [];
    if (!list.length) { wrap.hidden = true; return; }
    wrap.hidden = false;
    box.innerHTML = '';
    list.forEach(function (entry) {
      var item = document.createElement('div');
      item.className = 'raw-item';
      var head = document.createElement('div');
      head.className = 'raw-head';
      head.textContent = '[' + entry.at + '] ' + (KIND[entry.kind] || '记录') + ' · ' + entry.title;
      var pre = document.createElement('pre');
      pre.textContent = entry.text;
      item.appendChild(head);
      item.appendChild(pre);
      box.appendChild(item);
    });
  }

  function postOnce(token, path, payload) {
    return fetch(CONTROL + path, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Control-Token': token },
      body: JSON.stringify(payload || {})
    });
  }

  function post(path, payload) {
    return getToken()
      .then(function (token) {
        return postOnce(token, path, payload).then(function (response) {
          // 控制服务重启会换 token，页面还拿着旧的：取一次新的再重试
          if (response.status !== 403) { return response; }
          return getToken(true).then(function (fresh) {
            return postOnce(fresh, path, payload);
          });
        });
      })
      .then(function (response) {
        return response.json().then(function (data) {
          if (!response.ok || !data.ok) { throw new Error(data.error || ('HTTP ' + response.status)); }
          renderTranscript(data);
          return data;
        });
      });
  }

  return {
    el: el, setVerdict: setVerdict, log: log, label: label,
    init: init, request: request, post: post, renderTranscript: renderTranscript,
    GATEWAY: GATEWAY, BASELINE: BASELINE, BEFORE_XFF: BEFORE_XFF, LAB: LAB
  };
})();
