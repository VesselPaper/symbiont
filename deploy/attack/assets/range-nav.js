/* 左侧导航：单项攻击、攻击链。 */
(function () {
  var links = [
    { key: 'overview', href: '/attack/', label: '单项攻击' },
    { key: 'chain', href: '/attack/chain.html', label: '攻击链' }
  ];

  var page = document.body.getAttribute('data-page') || '';
  var html = '<div class="brand"><b>共生之缚</b><span>攻防靶场</span></div><nav>';
  links.forEach(function (item) {
    var on = item.key === page ? ' class="on"' : '';
    html += '<a href="' + item.href + '"' + on + '>' + item.label + '</a>';
  });
  html += '</nav>';

  var rail = document.getElementById('rail');
  if (rail) { rail.innerHTML = html; }
})();
