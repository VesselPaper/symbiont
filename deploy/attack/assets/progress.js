/* 重置 / 重新部署时的进度浮层。
 *
 * 这两个动作都要十几秒，页面只有一个按钮时台上看不出在进行；这里给一个
 * 不定长的进度条和已用时间，完成或失败时把状态说清楚。
 *
 * 用法：
 *   var p = RangeProgress.start('正在重置靶场环境', '还原代码、重建演示站', 'green');
 *   p.set('正在重建演示站'); p.done('环境已重置'); p.fail('重置失败：...');
 */
(function () {
  var style = document.createElement('style');
  style.textContent = [
    '.rp-mask{position:fixed;inset:0;background:rgba(4,5,3,.72);z-index:200;',
    'display:flex;align-items:center;justify-content:center;}',
    '.rp-card{width:min(460px,88vw);background:#101210;border:1px solid #24271f;border-radius:16px;',
    'padding:26px 28px;color:#e6e8e2;font:14px/1.8 "Segoe UI","Microsoft YaHei",system-ui,sans-serif;}',
    '.rp-card h3{margin:0 0 6px;font-size:18px;font-weight:600;color:#e6e8e2;}',
    '.rp-sub{color:#878c81;font-size:13px;}',
    '.rp-bar{position:relative;height:8px;border-radius:999px;background:#1c1f19;margin:18px 0 10px;overflow:hidden;}',
    '.rp-fill{position:absolute;top:0;left:-40%;width:40%;height:100%;border-radius:999px;',
    'background:#00e676;animation:rp-run 1.1s ease-in-out infinite;}',
    '@keyframes rp-run{0%{left:-40%}100%{left:100%}}',
    '.rp-card.blue .rp-fill{background:#4f8cff;}',
    '.rp-card.red .rp-fill{background:#ff3b30;}',
    '.rp-state{color:#cfd6e4;font-size:13px;}',
    '.rp-time{color:#878c81;font-size:12px;margin-left:8px;}',
    '.rp-card.done .rp-fill{animation:none;left:0;width:100%;}',
    '.rp-card.fail .rp-fill{animation:none;left:0;width:100%;background:#ff3b30;}',
    '.rp-card.fail .rp-state{color:#ff8a80;}'
  ].join('');
  document.head.appendChild(style);

  var mask = null, card = null, state = null, timer = null, tick = null, started = 0;

  function close() {
    if (mask && mask.parentNode) { mask.parentNode.removeChild(mask); }
    mask = card = state = timer = null;
  }

  function elapsed() {
    if (!timer) { return; }
    timer.textContent = '已用 ' + Math.max(0, Math.round((Date.now() - started) / 1000)) + ' 秒';
  }

  window.RangeProgress = {
    start: function (title, subtitle, kind) {
      close();
      mask = document.createElement('div');
      mask.className = 'rp-mask';
      card = document.createElement('div');
      card.className = 'rp-card' + (kind ? ' ' + kind : '');
      card.innerHTML = '<h3></h3><div class="rp-sub"></div>'
        + '<div class="rp-bar"><div class="rp-fill"></div></div>'
        + '<div><span class="rp-state"></span><span class="rp-time"></span></div>';
      card.querySelector('h3').textContent = title;
      card.querySelector('.rp-sub').textContent = subtitle || '';
      mask.appendChild(card);
      document.body.appendChild(mask);
      state = card.querySelector('.rp-state');
      timer = card.querySelector('.rp-time');
      started = Date.now();
      elapsed();
      tick = setInterval(elapsed, 1000);

      var api = {
        set: function (text) { if (state) { state.textContent = text; } },
        done: function (text) {
          if (tick) { clearInterval(tick); tick = null; }
          if (card) { card.classList.add('done'); }
          if (state) { state.textContent = text || '完成'; }
          setTimeout(close, 1200);
        },
        fail: function (text) {
          if (tick) { clearInterval(tick); tick = null; }
          if (card) { card.classList.add('fail'); }
          if (state) { state.textContent = text || '失败'; }
          if (mask) { mask.addEventListener('click', close); }
        },
        close: close
      };
      return api;
    }
  };
})();
