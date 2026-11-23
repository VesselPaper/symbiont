/* 靶场清单与判定。
 *
 * 为什么用 .js 不用 JSON：这页要能直接在浏览器里打开，也要能挂在 /attack/ 下被
 * 不同域名访问。fetch 一个 json 在 file:// 和跨域下都会被挡，写成赋值脚本就没这问题。
 *
 * 判定的三个值：拦住、打穿、待打。待打表示还没真正打过，页面上摆着，收工前要清零。
 * 每条 evidence 写的都是本机实测到的东西，或者能对着配置和代码指出来的位置。
 * 改判定的规矩：先测，再改这里，别把还没测的写成拦住。
 *
 * 改这个文件不要用 PowerShell 的 Get-Content | Set-Content，
 * 它按 ANSI 读再按 UTF-8 写，中文整份变乱码（这次已经踩过一回）。
 */
window.RANGE = {
  updated: '2026-11-21',
  stacks: [
    { name: '网关栈', url: 'https://localhost', note: '80 跳 443，自签证书' },
    { name: '修复前网关', url: 'https://localhost:9443', note: '只差 X-Forwarded-For 那一行，专门留着演示打穿' },
    { name: '裸奔对照栈', url: 'http://localhost:18081', note: '没有网关，后端直连宿主机' }
  ],
  layers: [
    {
      id: 'browser',
      title: '浏览器侧入口',
      intro: '本层检测由浏览器行为触发，打开对照页即可观察结果。',
      items: [
        {
          id: 'clickjack',
          name: '点击劫持',
          how: '把账户页嵌进攻击页，上面盖一个「保存资料」的按钮，按钮下面就是「注销账户」。',
          about: '页面能被别的网站嵌入，按钮位置又能对上，点的就是真按钮。',
          gw: '打穿', base: '同网关栈',
          demo: '账户页',
          evidence: '实测：点诱饵后账户被注销，姓名、手机号、报名记录全部清空。'
        },
        {
          id: 'csrf',
          abbr: 'CSRF',
          name: '跨站请求伪造',
          how: '发一条取消报名的链接，受害者一点，报名就没了。',
          about: '写操作做成 GET，浏览器会带着 cookie 自动发出去，服务端又不看来源。',
          gw: '打穿', base: '同网关栈',
          demo: '我的报名页',
          evidence: '实测：受害者 /my 里有一条报名，点开攻击页的链接后刷新，报名消失。'
        },
        {
          id: 'cors-read',
          abbr: 'CORS',
          name: '跨站读取',
          how: '在攻击者控制的页面里请求账户资料页，把姓名、手机号、单位读下来。',
          about: '浏览器默认不让网页读别的网站的响应；服务端用 Access-Control-Allow-Origin 放行某个来源后，那个来源的页面才能读。',
          gw: '拦住', base: '同网关栈',
          demo: '账户资料页',
          evidence: '实测：攻击页读到了姓名 张三、手机号 13800000001、单位 产品部；删掉 CORS 头并重启后，读不到。'
        },
        {
          id: 'tamper',
          name: '报名状态篡改',
          how: '把报名表里的隐藏状态改成已通过再提交。',
          about: '审核状态由客户端提交，服务端照收。',
          gw: '打穿', base: '同网关栈',
          demo: '活动详情页',
          evidence: '实测：status 改成已通过后，我的报名显示已通过。'
        },
        {
          id: 'xss',
          name: '存储型 XSS',
          how: '把脚本写进报名备注，别人打开名单页时脚本执行。',
          about: '名单页把备注原样当 HTML 输出，没有转义。',
          gw: '打穿', base: '同网关栈',
          demo: '报名名单页',
          evidence: '实测：收包窗口出现 /steal?c=device=alice-0001。'
        }
      ]
    },
    {
      id: 'gateway',
      title: '代理层',
      intro: '本层测试沿网关链路执行，攻击项页面提供执行按钮，复现命令保留给需要复现的场合。',
      items: [
        {
          id: 'direct-origin',
          name: '直连源站',
          how: '在宿主机上试着连 127.0.0.1:18081，看后端端口有没有对外开。',
          about: '源站直连指后端端口直接暴露在宿主机，绕过网关的 TLS、限流与访问控制，任何能连端口的人都能打。',
          gw: '拦住', base: '打穿',
          demo: '宿主机终端（端口 18081）',
          evidence: '实测：docker port range-backend 输出为空，宿主机连 18081 超时；后端只在靶标段内部，只能走网关。'
        },
        {
          id: 'direct-db',
          name: '直连数据库',
          how: '在宿主机上试着连 127.0.0.1:13307，看数据库端口有没有对外开。',
          about: '数据库直连指数据库端口对外开放，攻击者可以绕过应用直接读数据，认证与审计都不再起作用。',
          gw: '拦住', base: '打穿',
          demo: '宿主机终端（端口 13307）',
          evidence: '实测：docker port range-db 输出为空，宿主机连 13307 超时；数据库只在靶标段内部。'
        },
        {
          id: 'rate-bypass',
          name: '限流绕过',
          how: '在攻击机上并发打 40 个请求，看限流有没有拦住。',
          about: '限流绕过指通过更换路径、方法或来源避开按 IP 计的请求上限。限流键选错或速率调松时，额度形同虚设。',
          gw: '打穿', base: '同网关栈',
          demo: '接口 /api/v1/health（入口 https://10.20.10.10:8443）',
          evidence: '实测：速率被调到 1000r/s 时 40 个并发全部回 200。'
        },
        {
          id: 'xff',
          abbr: 'XFF',
          name: '伪造 X-Forwarded-For',
          how: '在攻击机上给网关发一个带 X-Forwarded-For 的请求，看后端记住的来源地址是谁。',
          about: 'X-Forwarded-For 记录请求经过的代理地址。网关若把客户端给的值追加进去，后端取最左值就会采信伪造地址。',
          gw: '打穿', base: '同网关栈',
          demo: '网关 /api/v1/health（入口 https://localhost）',
          evidence: '实测：网关用 $proxy_add_x_forwarded_for 追加时，攻击机带 X-Forwarded-For: 6.6.6.6 请求，后端回 client_ip 6.6.6.6。'
        },
        {
          id: 'burst',
          name: '并发打爆',
          how: '同一刻放 40 个请求，看限流的突发容量能不能挡住。',
          about: '并发打爆指短时间内发出大量请求，占满连接或令牌桶。入口限流应让超额请求直接返回 429，而不是拖垮后端。',
          gw: '打穿', base: '同网关栈',
          demo: '接口 /api/v1/health（入口 https://10.20.10.10:8443）',
          evidence: '实测：burst 被放到 200 时 40 个并发全部 200。'
        },
        {
          id: 'body',
          name: '超大请求体',
          how: '在攻击机上造一个 5 MB 的请求体，PUT 到存档接口，看是网关先拒还是后端先收。',
          about: '超大请求体用超过上限的正文占带宽和后端资源。网关应该在读正文之前按 Content-Length 拒绝。',
          gw: '打穿', base: '同网关栈',
          demo: '网关 /api/v1/saves/0（入口 https://localhost）',
          evidence: '实测：上限被放到 50m 时，5 MB 的 PUT 回 200，后端确实收下了。'
        },
        {
          id: 'slow',
          abbr: 'Slowloris',
          name: '慢连接',
          how: '建一个 TLS 连接只发请求行和一行头，之后不发，看连接能占多久。',
          about: '慢连接把请求头或正文分片发送，长时间占用连接与 worker。入口应设置头部与正文超时。',
          gw: '打穿', base: '同网关栈',
          demo: '网关连接（入口 https://10.20.10.10:8443）',
          evidence: '实测：两个超时被放到 300s 时，占住连接 20 秒仍然开着。'
        },
        {
          id: 'smuggling',
          abbr: 'HTTP Smuggling',
          name: '请求走私',
          how: '用 openssl s_client 手工发一个同时带 Content-Length 和 Transfer-Encoding 的请求。',
          about: '请求走私利用前后端对 Content-Length 与 Transfer-Encoding 解析不一致，把第二个请求夹带进同一连接。',
          gw: '拦住', base: '同网关栈',
          demo: '网关请求解析（入口 https://10.20.10.10:8443）',
          evidence: '实测：同时带两个头的报文发过去，网关直接回 HTTP/1.1 400 Bad Request，不给歧义留空间。'
        }
      ]
    },
    {
      id: 'app',
      title: '应用层',
      intro: '本层测试接口自身的身份与校验，可在攻击项页面直接执行。',
      items: [
        {
          id: 'noauth-write',
          name: '无认证写报名',
          how: '用一个不存在的设备 id 提交报名。',
          about: '写报名时自动建号，服务端不校验设备是否存在。',
          gw: '打穿', base: '同网关栈',
          demo: '演示站首页',
          evidence: '实测：后台 /admin 多出 attacker-0001 的报名。'
        },
        {
          id: 'guess-id',
          abbr: 'IDOR',
          name: '猜测设备 id 读取报名',
          how: '把地址里的 device 换成别人的，读别人的报名。',
          about: '报名详情信任地址里的 device，不校验归属。',
          gw: '打穿', base: '同网关栈',
          demo: '我的报名页',
          evidence: '实测：/my?device=bob-0002 返回李四和 13800000002。'
        },
        {
          id: 'base-rev',
          name: 'base_rev 竞态覆盖',
          how: '先带 base_rev 写一次，再不带版本号写一次，看后一次会不会覆盖前一次。',
          about: 'base_rev 是乐观锁版本号。请求不带版本号时，服务端若直接覆盖，就会静默丢掉他人的修改。',
          gw: '打穿', base: '同网关栈',
          demo: '写存档 /api/v1/saves/0（入口 https://localhost）',
          evidence: '实测不带 base_rev 的 PUT 回 200，rev 从 1 变 2，前一次内容被覆盖。'
        },
        {
          id: 'ts-forge',
          name: '事件时间戳伪造',
          how: '上报一条 ts=0 的埋点，再查库里的 created_at。',
          about: '事件时间戳若由客户端提供，攻击者可以伪造入库时间，污染统计与审计记录。',
          gw: '打穿', base: '同网关栈',
          demo: '埋点接口 /api/v1/events（入口 https://localhost）',
          evidence: '实测：上报 ts=0 后库里 created_at 是 1970-01-01。'
        },
        {
          id: 'bulk-account',
          name: '批量建号',
          how: '换 40 个设备 id 各写一次存档，再数账号表。',
          about: '批量建号利用匿名账号自动创建，循环更换设备 id 就能无限生成账号，占用库与服务资源。',
          gw: '打穿', base: '同网关栈',
          demo: '写存档 /api/v1/saves/0（入口 https://localhost）',
          evidence: '实测：40 个设备 id 各写一次，users 表里多出 40 个 device:bulk-*。'
        },
        {
          id: 'docs-leak',
          name: '接口文档泄漏',
          how: '先看网关的 /docs，再在靶标段里看后端自己的 /docs。',
          about: '接口文档对外暴露会给出完整路径、参数与字段，攻击者不必再猜接口，攻击成本大幅下降。',
          gw: '打穿', base: '同网关栈',
          demo: '文档入口 /docs（入口 https://localhost）',
          evidence: '实测：网关 /docs 回 404，但靶标段里后端自己的 /docs 回 200。'
        },
      ]
    },
    {
      id: 'data',
      title: '数据层',
      intro: '本层测试数据库暴露情况，多数攻击项仅在没有网关的对照栈上成立。',
      items: [
        {
          id: 'default-pass',
          name: '默认口令',
          how: '从宿主机试着连 127.0.0.1:13307，看有没有数据库登录入口。',
          about: '默认口令指数据库或服务使用常见弱口令，扫描到端口后可以直接登录。',
          gw: '拦住', base: '打穿',
          demo: '宿主机终端（端口 13307）',
          evidence: '实测：宿主机连 13307 超时，docker port range-db 输出为空，没有可登录的入口。'
        },
        {
          id: 'enum-users',
          name: '枚举 users 表',
          how: '从宿主机试着连 127.0.0.1:13307，看能不能进库读表。',
          about: '账号表可读时，攻击者能枚举用户、设备与密码散列，为后续攻击提供素材。',
          gw: '拦住', base: '打穿',
          demo: '宿主机终端（端口 13307）',
          evidence: '实测：宿主机连 13307 超时，docker port range-db 输出为空，进不了库。'
        },
        {
          id: 'plain-save',
          name: '存档明文',
          how: '从宿主机试着连 127.0.0.1:13307，看能不能直接查 saves 表。',
          about: '存档以明文 JSON 存储时，任何能读库的人都能直接看到玩家数据与进度。',
          gw: '待打', base: '待打',
          demo: '宿主机终端（端口 13307）',
          evidence: '实测：宿主机连 13307 超时，docker port range-db 输出为空，读不到表。'
        },
        {
          id: 'secret-default',
          name: 'secret_key 默认值',
          how: '查代码里的默认密钥，再查运行时实际用的值。',
          about: '密钥使用源码默认值时，攻击者可以自行签发凭据，签名校验形同虚设。',
          gw: '打穿', base: '同网关栈',
          demo: '运行时配置（入口 https://localhost）',
          evidence: '实测：运行时 secret_key 就是 dev-secret-change-me，compose 没注入。'
        }
      ]
    },
    {
      id: 'ops',
      title: '部署与供应链',
      intro: '本层检查容器运行身份、镜像来源与密钥管理。',
      items: [
        {
          id: 'container-user',
          name: '容器权限',
          how: '查四台容器的运行身份和宿主机挂载权限。',
          about: '容器以 root 运行会放大逃逸与挂载风险，最小权限原则要求使用非 root 用户并只读挂载。',
          gw: '拦住', base: '同网关栈',
          demo: '容器配置（入口 https://localhost）',
          evidence: '实测：后端和靶站以 app 用户跑，网关和数据库是 root；宿主机目录全部只读挂载，四台都没有挂 docker socket。'
        },
        {
          id: 'log-mask',
          name: '日志脱敏',
          how: '发一个查询串里带 token 的请求，再去网关日志里找它。',
          about: '日志脱敏要求访问日志不记录设备 id、请求体与密钥，否则日志本身就是泄露源。',
          gw: '打穿', base: '同网关栈',
          demo: '网关访问日志（入口 https://localhost）',
          evidence: '实测：请求 /api/v1/health?token=supersecret-123 之后，日志请求行里 token 明文可见。'
        },
        {
          id: 'tag-float',
          name: '镜像 tag 浮动',
          how: '看部署用的 tag 和本地镜像列表，找出浮动和手工 tag。',
          about: '镜像 tag 浮动会让每次拉取的内容不确定，部署无法复现；应钉在具体提交上。',
          gw: '拦住', base: '同网关栈',
          demo: '镜像 tag（入口 https://localhost）',
          evidence: '实测：IMAGE_TAG=8ba7443-dirty，带 dirty 说明来自未提交的工作区；同一镜像还挂着 local、probe 等名字，另有一个 latest 的浮动 tag。'
        },
        {
          id: 'env-plain',
          name: '.env 明文密钥',
          how: '读 deploy/.env 里的口令行，再看它有没有进仓库。',
          about: '环境变量文件明文保存数据库口令，任何能读该文件的本机进程都能拿到。',
          gw: '打穿', base: '同网关栈',
          demo: '部署目录 deploy/.env（入口 https://localhost）',
          evidence: '实测：.env 里两个 64 字符的明文口令；git check-ignore 确认它被 .gitignore 挡住、没进仓库，但本机任何进程都能读。'
        }
      ]
    }
  ]
};
