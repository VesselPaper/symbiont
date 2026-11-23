# 09 伪造 X-Forwarded-For

## 一、这个知识点在讲什么

### 1.1 通俗版

一条请求从你的电脑发到服务器，中间可能经过代理、网关、负载均衡好几站。每一站都想知道"这个请求最初是谁发的"，因为限流、封禁、记审计日志都要按来源地址算。

麻烦在于，这个"来源地址"不是靠连接本身认出来的，而是写在请求头里的一个字段，叫 `X-Forwarded-For`，而请求头是客户端自己写的。

打个比方：你去办事，前台要登记你是谁。前台不看身份证，只看你递过来的一张纸条，纸条上写"我是 6.6.6.6"。你写谁，它就记谁。

正常的做法是：最后一站（网关）亲眼见到了你，由它自己把纸条写上它看到的真实地址，再往后传。它不该把你递进来的那张纸条原样叠在最上面。

被打穿的做法正好相反：网关用"追加"的方式处理——你写的"我是 6.6.6.6"留在最左边，网关自己的地址接在后面。后端从最左边读起，读到的就是你自己写的那个。

所以这一项防起来就一句话：**入口那一层必须覆盖写，不能追加；后端只信自己部署的那层代理。**

### 1.2 专业版

- `X-Forwarded-For` 是 HTTP 请求头，多跳时用逗号分隔，形如 `客户端, 代理1, 代理2`。
- "最左边是原始客户端"只是约定，这个头没有任何签名，客户端可以随手写。
- 伪造成立要三个条件同时满足：
  1. 客户端能设置这个头，任何 HTTP 客户端都能；
  2. 网关用 `$proxy_add_x_forwarded_for` 这类追加语义，把客户端给的值保留在最左；
  3. 应用层取最左值。本项目 `server/app/routers/health.py` 的 `client_ip()` 就是 `forwarded.split(",")[0]`，取的正是最左边。
- 打穿之后能做的事：每次换一个伪造地址就是一份新的限流额度；污染审计日志；绕过 IP 白名单；把攻击记录挂到别人头上。
- 正确写法：
  - 单一入口：`proxy_set_header X-Forwarded-For $remote_addr;`，覆盖写。
  - 前面还有可信代理：用 `ngx_http_realip_module`，`set_real_ip_from <可信网段>` + `real_ip_header X-Forwarded-For` + `real_ip_recursive on`，后端只认最后一跳可信代理给的地址。
  - 应用侧：不要把裸头当成身份，取地址之前先确认请求确实来自自己部署的代理。

## 二、演示步骤

### 2.1 上台前确认三座栈都在

| 地址 | 角色 | 期望回显 |
|---|---|---|
| `https://localhost`（443） | 正式网关，覆盖写 | `172.18.0.1`（真实对端） |
| `https://localhost:9443` | 修复前网关，追加写 | `6.6.6.6`（伪造值） |
| `http://localhost:18081` | 裸奔对照栈，没有网关 | `6.6.6.6`（伪造值） |

先确认三条都通：

```powershell
curl.exe -k -s -o NUL -w "%{http_code}`n" https://localhost/api/v1/health
curl.exe -k -s -o NUL -w "%{http_code}`n" https://localhost:9443/api/v1/health
curl.exe -s -o NUL -w "%{http_code}`n" http://localhost:18081/api/v1/health
```

三条都是 200 才往下。第三条不是 200，说明裸奔栈没起，点一次仓库根目录的 `双击打开靶场.bat`。

### 2.2 攻击方：先打穿，一条一条敲

往修复前的网关发一个带伪造来源的请求：

```powershell
curl.exe -k -s -H "X-Forwarded-For: 6.6.6.6" https://localhost:9443/api/v1/health
```

回：

```json
{"status":"ok","service":"symbiont-server","version":"0.1.0","instance":"node-2","client_ip":"6.6.6.6"}
```

后端认了 `6.6.6.6`。接着证明这不是 9443 一台的毛病，同一个请求打正式网关：

```powershell
curl.exe -k -s -H "X-Forwarded-For: 6.6.6.6" https://localhost/api/v1/health
```

回 `"client_ip":"172.18.0.1"`，这一台不认。

再打裸奔栈，说明没有网关时连"覆盖写"这一层都不存在：

```powershell
curl.exe -s -H "X-Forwarded-For: 6.6.6.6" http://localhost:18081/api/v1/health
```

回 `"client_ip":"6.6.6.6"`，一样被打穿。

三条回显摆在一起：同一份请求，两台网关两种结果，差别就在一行配置。

### 2.3 防守方：改哪一行，加什么代码

打穿的那一行在 [default.conf.template](../../deploy/nginx/templates/default.conf.template) 第 112 行，正式网关现在写的是覆盖：

```nginx
proxy_set_header X-Forwarded-For   $remote_addr;
```

9443 那台不是抄了一份旧配置，是拿同一份配置把这一行改回追加，别处一概不动（[Dockerfile.before-xff](../../deploy/ops/Dockerfile.before-xff) 第 20 到 23 行）：

```dockerfile
RUN sed -i \
      's|proxy_set_header X-Forwarded-For   \$remote_addr;|proxy_set_header X-Forwarded-For   $proxy_add_x_forwarded_for;|' \
      /etc/nginx/templates/default.conf.template \
 && grep -q 'proxy_add_x_forwarded_for' /etc/nginx/templates/default.conf.template
```

所以"两台只差这一行"是有出处的，不是台上顺口说的。

完整的一组转发头应该这样写：

```nginx
proxy_set_header Host              $host;
proxy_set_header X-Real-IP         $remote_addr;
proxy_set_header X-Forwarded-For   $remote_addr;
proxy_set_header X-Forwarded-Proto $scheme;
```

前面还有一层 CDN 或负载均衡时，不能再用 `$remote_addr` 硬覆盖，得用 realip 模块把可信那一跳剥出来：

```nginx
set_real_ip_from 10.0.0.0/8;
real_ip_header   X-Forwarded-For;
real_ip_recursive on;
```

应用侧 `health.py` 这段本身没错，它成立的前提是"前面那层一定会覆盖写"：

```python
forwarded = request.headers.get("x-forwarded-for", "")
if forwarded:
    return forwarded.split(",")[0].strip()
```

前面那层一换，这段就从正常代码变成漏洞。这也是注释里为什么要写明这个前提。

### 2.4 验证：防守方敲命令确认

防守改完，重发同样的伪造请求，看回显是不是真实对端：

```powershell
curl.exe -k -s -H "X-Forwarded-For: 6.6.6.6" https://localhost/api/v1/health
```

回到 `172.18.0.1` 才算防住，还是 `6.6.6.6` 就是没改对。

再把两个头一起伪造，确认兜底那条路也不会被绕：

```powershell
curl.exe -k -s -H "X-Forwarded-For: 6.6.6.6" -H "X-Real-IP: 7.7.7.7" https://localhost/api/v1/health
```

仍然回 `172.18.0.1`，因为 `X-Real-IP` 也是网关用 `$remote_addr` 覆盖写的。

最后要说明白：9443 和 18081 这两台是**刻意留着的打穿样本**，不是没修好，不要动它们。验证只认 443 这一条。

## 三、页面目录

本项有两个页面：知识点页 `/attack/scene/xff.html`，演示页 `/attack/scene/xff.demo.html`。

### 3.1 知识点页

- 返回单项攻击
  - 左上角链接，回 `/attack/`
- 标题
  - 伪造 X-Forwarded-For
- 攻击（红色大标题）
  - 原理
    - XFF 记录请求经过的代理地址；网关原样追加客户端值，后端取最左值就会采信伪造地址
  - 前提
    - 客户端能设置这个头、网关是追加写、后端取最左值，三条同时成立
  - 步骤
    - 1 条：按「三栈对照」，把同一份伪造值发给三座栈
  - 演示
    - 「进入演示页」按钮
  - 证据
    - 演示对象：正式网关（判定评的是项目网关）
    - 实测证据一段：修复前回显 6.6.6.6，改完之后回显 172.18.0.1
    - 折叠的「复现命令」
  - 影响
    - 伪造来源 IP，绕过按 IP 的限流、审计和访问控制
- 防守（蓝色大标题）
  - 分析
    - 根因是追加写，客户端塞的值留在最左边
  - 措施
    - 入口覆盖写，后端只取可信跳
  - 演示
    - 「复现演示」按钮，回演示页
  - 验证
    - 覆盖写之后回显真实对端地址
- 左导航
  - 固定两项：单项攻击、攻击链

### 3.2 演示页

- 顶栏
  - 返回：回知识点页
  - 演示模式：标记当前是演示页
- 标题
  - 伪造 X-Forwarded-For
- 舞台（浏览器样式的框）
  - 地址栏：`https://localhost/api/v1/health`
  - 小标签：三栈对照
  - 页内标题：来源地址是谁说了算
  - 说明：同一份 X-Forwarded-For 发给三座栈，看后端认谁
  - 输入框：伪造的来源，默认 `6.6.6.6`
  - 按钮：三栈对照
  - 按钮：恢复默认 6.6.6.6
  - 结果卡 ×3：正式网关 443、修复前网关 9443、裸奔对照栈 18081
- 防守演示卡
  - 分析
  - 措施
  - 验证
  - 链接：看完整防守步骤
- 原始记录
  - 默认折叠，点按钮后展开
  - 每次请求的方法、URL、请求头，以及响应的状态行和原样正文

### 3.3 这一页要改的地方

| 现在 | 问题 | 改成 |
|---|---|---|
| 「三栈对照」按钮 | 一个按钮把三座栈都打了，看不到攻击方怎么构造请求 | 换成三条命令，一条一条敲，回显落在原来那三个结果卡上 |
| 输入框「伪造的来源」 | 值应该写在命令的 `-H` 参数里 | 删掉输入框，值进命令 |
| 「恢复默认 6.6.6.6」按钮 | 输入框删了，它就没有存在意义 | 删掉 |

三个结果卡保留，它们是命令回显的落点，不要动。
