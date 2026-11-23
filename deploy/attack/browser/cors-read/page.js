(function () {
  var out = document.getElementById('corsOut');
  fetch('https://localhost/api/v1/health')
    .then(function (r) { return r.text(); })
    .then(function (t) { out.textContent = '读取成功：' + t; })
    .catch(function (e) { out.textContent = '读取失败：' + e.message; });
})();
