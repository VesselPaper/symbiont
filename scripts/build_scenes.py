"""生成 28 个场景页。

为什么要脚本：28 页结构一样（场景框 + 控制条 + 讲解），手写 28 份改一次要改 28 处。
每页只放自己那一个场景的 HTML/JS，共用样式和渲染逻辑在 scene.css / scene.js 里。
防守文案在 scripts/defense.json，和判定/证据分开维护。

    python scripts/build_scenes.py
"""
import html
import json
from urllib.parse import quote
import pathlib
import subprocess

ROOT = pathlib.Path(__file__).resolve().parent.parent
ATTACK = ROOT / "deploy" / "attack"
OUT = ATTACK
VERSION = "20261122j"
# 重置按钮单独一个版本号：它有自己的文件，改它不必连带改样式表的版本。
RESET_VERSION = "20261122h"
# 攻击步骤抽屉：数据文件和脚本各一个，版本单独管
STEPS_VERSION = "20261123s"
# 关卡定义放在靶场环境里，和「未修补丁」「防守改哪里」放在一起
RANGE_SCENES = ROOT / "deploy" / "range" / "scenes"
# 有独立演示站的关卡：打开链接先过控制服务，由它按需启动对应的服务器
DEMO_LEVELS = {"csrf", "clickjack", "xss", "tamper", "guess-id", "noauth-write", "cors-read"}

def esc(value) -> str:
    return html.escape(str(value), quote=True)


PAGE = """<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{name} · 攻防靶场</title>
<link rel="stylesheet" href="/attack/assets/range.css?v={version}">
</head>
<body data-page="overview">
<div class="shell">
  <aside class="rail" id="rail"></aside>

  <main class="content">
    <a class="page-back" href="/attack/" title="返回单项攻击" aria-label="返回单项攻击">←</a>

    <header class="hero">
      <div class="hero-main">
        <h1>{name}{abbrblock}</h1>
      </div>
    </header>
{sceneblock}
    <section class="knowledge">
      <h2>演示</h2>
      <div class="next-bar">
        <a class="btn btn-primary" id="enterDemo" href="{demolink}">进入演示页</a>
        <a class="btn btn-blue" href="{consoleurl}">蓝队控制台</a>
      </div>
    </section>

    <h2 class="part-title attack">攻击</h2>

    <section class="knowledge">
      <h2>原理</h2>
      <p>{about}</p>
      <p>{defanalysis}</p>
    </section>

    <section class="knowledge">
      <h2>前提</h2>
      <p>{premise}</p>
    </section>

    <section class="knowledge">
      <h2>证据</h2>
{evblock}
    </section>

    <h2 class="part-title defense">防守</h2>

    <section class="knowledge defense">
      <h2>措施</h2>
      <p>{defense}</p>
    </section>

    <section class="knowledge defense">
      <h2>验证</h2>
      <p>{verify}</p>
    </section>
{notesblock}
  </main>
</div>
<script src="/attack/assets/range-nav.js?v={version}"></script>
<script src="/attack/assets/steps-data.js?v={stepsversion}"></script>
<script src="/attack/assets/steps-drawer.js?v={stepsversion}"></script>
<script src="/attack/assets/progress.js?v={resetversion}"></script>
<script src="/attack/assets/reset-prompt.js?v={resetversion}"></script>
</body>
</html>
"""

STEP_ROW = """        <div class="step">
          <span class="no">{no}</span>
          <span class="act">{label}</span>
          <span class="exp"><b>{does}</b>{why}</span>
{cmdblock}
{linesblock}
        </div>"""

DEMO = """<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<link rel="stylesheet" href="/attack/assets/scene.css?v={version}">
</head>
<body>
<div class="s-bar">
  <a class="s-back" href="/attack/{pagepath}/">返回</a>
</div>

<main class="s-wrap">
  <section class="s-stage" id="stage">
{body}
  </section>

  <details class="s-raw" id="raw" hidden>
    <summary>原始记录</summary>
    <div class="s-term" id="rawBody"></div>
  </details>
</main>

<script src="/attack/assets/scene.js?v={version}"></script>
<script>
  Scene.init({{ id: '{sid}' }});
</script>
{script}
<script src="/attack/assets/steps-data.js?v={stepsversion}"></script>
<script src="/attack/assets/steps-drawer.js?v={stepsversion}"></script>
<script src="/attack/assets/progress.js?v={resetversion}"></script>
<script src="/attack/assets/reset-button.js?v={resetversion}"></script>
</body>
</html>
"""


DEMO_REDIRECT = """<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta http-equiv="refresh" content="0;url={url}">
<title>演示</title>
</head>
<body>
<a href="{url}">去演示</a>
</body>
</html>
"""



def load_items():

    script = (
        "global.window = {};"
        "require('" + str(ATTACK / "assets" / "range-data.js").replace("\\", "/") + "');"
        "process.stdout.write(JSON.stringify(window.RANGE));"
    )
    out = subprocess.run(["node", "-e", script], capture_output=True, check=True)
    return json.loads(out.stdout.decode("utf-8"))


def load_defense() -> dict:
    """防守文案单独放一份，和判定/证据分开维护。"""
    path = ROOT / "scripts" / "defense.json"
    if not path.exists():
        return {}
    return json.loads(path.read_text(encoding="utf-8"))


def load_details() -> dict:
    """每个知识点的前提、影响、防守分析、验证文案。"""
    path = ROOT / "scripts" / "item-details.json"
    if not path.exists():
        return {}
    return json.loads(path.read_text(encoding="utf-8"))


def load_range_scene(sid: str) -> dict:
    """关卡定义：场景、剧本、告警、得分点。没定义这一关就返回空。"""
    path = RANGE_SCENES / (sid + ".json")
    if not path.exists():
        return {}
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError:
        return {}


def render_scene_block(item: dict, purpose: str, impact: str, story: dict | None = None) -> str:
    """场景讲一个小故事：受害、攻击、结果三段；没有故事就退回原来的三行。"""
    if story and story.get("cause"):
        pairs = (("起因", story.get("cause", "")),
                 ("攻击者", story.get("attacker", "")),
                 ("结果", story.get("result", "")))
    elif story and story.get("victim"):
        pairs = (("受害者", story.get("victim", "")),
                 ("攻击者", story.get("attacker", "")),
                 ("结果", story.get("result", "")))
    else:
        pairs = (("攻击者", item.get("how", "")), ("目的", purpose), ("影响", impact))
    rows = "".join(
        f'      <p class="scene-row"><b>{esc(label)}</b>{esc(text)}</p>\n'
        for label, text in pairs
        if text
    )
    if not rows:
        return ""
    return f"""    <section class="knowledge">
      <h2>场景</h2>
{rows}    </section>
"""


def render_notes(scene: dict) -> str:
    """告警和得分点单独一段，不塞进场景。"""
    alert = scene.get("alert") or {}
    flag = scene.get("flag") or {}
    if not alert.get("what") and not flag.get("expect"):
        return ""
    notes = ""
    if alert.get("what"):
        notes += (f'      <p class="hint"><b>告警</b>：{esc(alert.get("where", ""))}，'
                  f'{esc(alert["what"])}。看法：{esc(alert.get("how", ""))}</p>\n')
    if flag.get("expect"):
        notes += (f'      <p class="hint"><b>得分点</b>：{esc(flag.get("where", ""))}，'
                  f'{esc(flag["expect"])}。核对：{esc(flag.get("check", ""))}</p>\n')
    return f"""    <section class="knowledge">
      <h2>告警与得分点</h2>
{notes}    </section>
"""


def main():
    data = load_items()
    scenes = json.loads((ROOT / "scripts" / "scenes.json").read_text(encoding="utf-8"))
    steps_map = json.loads((ROOT / "scripts" / "scene-steps.json").read_text(encoding="utf-8"))
    defense_map = load_defense()
    details_map = load_details()
    results = load_results()
    OUT.mkdir(exist_ok=True)
    total = sum(len(layer["items"]) for layer in data["layers"])
    made, missing, no_steps = 0, [], []
    demo_count = 0
    steps_out = {}
    steps_def_out = {}

    for layer in data["layers"]:
        for index, item in enumerate(layer["items"], start=1):
            scene = scenes.get(item["id"])
            if not scene:
                missing.append(item["id"])
                continue
            body_file = ROOT / "scripts" / "scenes" / (item["id"] + ".html")
            script_file = ROOT / "scripts" / "scenes" / (item["id"] + ".js")
            body = (body_file.read_text(encoding="utf-8").lstrip("\ufeff").rstrip()
                    if body_file.exists() else "")
            script = ""
            page_js = ""
            if script_file.exists():
                # 每关自己的脚本放在这一关的目录里，不塞回公共 assets
                page_js = script_file.read_text(encoding="utf-8").rstrip()
                script = (f'<script src="/attack/{layer["id"]}/{item["id"]}/page.js'
                          f'?v={VERSION}"></script>')

            step_list = steps_map.get(item["id"])
            if not step_list:
                no_steps.append(item["id"])
                step_list = []
            # 跨站演示必须从另一个主机名打开，否则跟存档站同站，打不出跨站效果
            demo_host = "http://localhost:18080" if item["id"] == "csrf" else ""
            scene_def = load_range_scene(item["id"])
            demo_url = scene_def.get("demo_url", "")
            demolink = demo_url or f"{demo_host}/attack/{layer['id']}/{item['id']}/demo.html"
            # 有独立演示站的关，链接先过控制服务：它负责启动服务器，起好了再跳过去
            if item["id"] in DEMO_LEVELS:
                demolink = f"http://127.0.0.1:18082/demo/{item['id']}"
            steprows = "\n".join(
                STEP_ROW.format(no=str(i).zfill(2), label=esc(s["label"]),
                                does=esc(s["does"]), why=("" if not s["why"] else "。" + esc(s["why"])),
                                cmdblock=(f'          <pre class="cmdline">{esc(s["cmd"])}</pre>'
                                          if s.get("cmd") else ""),
                                linesblock=("\n".join(
                                    ['          <ul class="steplines">']
                                    + [f'            <li>{esc(x)}</li>' for x in s["lines"]]
                                    + ['          </ul>']) if s.get("lines") else ""))
                for i, s in enumerate(step_list, start=1)
            )
            # 步骤分两套：攻击到最后一个非防守步骤为止，剩下的是防守
            split_at = next(
                (i for i, s in enumerate(step_list) if s["label"].startswith("防守")),
                len(step_list),
            )

            def step_dicts(items):
                return [
                    {"label": s["label"], "does": s["does"], "why": s["why"],
                     **({"cmd": s["cmd"]} if s.get("cmd") else {}),
                     **({"keys": s["keys"]} if s.get("keys") else {}),
                     **({"url": s["url"]} if s.get("url") else {}),
                     **({"hot": s["hot"]} if s.get("hot") else {}),
                     **({"hotcode": s["hotcode"]} if s.get("hotcode") else {}),
                     **({"lines": s["lines"]} if s.get("lines") else {}),
                     **({"note": s["note"]} if s.get("note") else {})}
                    for s in items
                ]

            steps_out[item["id"]] = step_dicts(step_list[:split_at])
            steps_def_out[item["id"]] = step_dicts(step_list[split_at:])

            saved = results.get(item["id"], {})
            evidence = saved.get("evidence") or item.get("evidence") or ""
            cmd = item.get("cmd") or ""
            demo_target = item.get("demo") or ""
            defense = defense_map.get(item["id"], "")
            detail = details_map.get(item["id"], {})
            premise = detail.get("premise") or item.get("about") or ""
            impact = detail.get("impact") or ""
            defanalysis = detail.get("analysis") or ""
            verify = detail.get("verify") or ""
            evblock = ""
            if evidence:
                demo_line = (f'      <p class="demo-target">演示对象：{esc(demo_target)}</p>\n'
                             if demo_target else "")
                cmd_html = (f'      <details class="cmd"><summary>复现命令</summary><pre>{esc(cmd)}</pre></details>\n'
                            if cmd else "")
                evblock = (demo_line
                           + f'      <p>{esc(evidence)}</p>\n'
                           + cmd_html).rstrip()
            console_url = ("/attack/deploy.html?level=" + item["id"]
                           + "&name=" + quote(item["name"])
                           + "&back=" + quote(f"/attack/{layer['id']}/{item['id']}/", safe=""))
            html_text = PAGE.format(
                name=esc(item["name"]), layer=esc(layer["title"]), no=index, total=total,
                abbrblock=(f' <span class="abbr">{esc(item["abbr"])}</span>'
                           if item.get("abbr") else ""),
                about=esc(item.get("about") or item.get("how") or ""),
                premise=esc(premise), impact=esc(impact),
                defanalysis=esc(defanalysis), verify=esc(verify),
                evblock=evblock, defense=esc(defense),
                steprows=steprows, version=VERSION, sid=item["id"], demohost=demo_host,
                demolink=demolink, consoleurl=console_url,
                sceneblock=render_scene_block(item, detail.get("purpose", ""), impact, detail.get("story")),
                notesblock=render_notes(scene_def),
                resetversion=RESET_VERSION, stepsversion=STEPS_VERSION,
            )
            page_dir = OUT / layer["id"] / item["id"]
            page_dir.mkdir(parents=True, exist_ok=True)
            if page_js:
                (page_dir / "page.js").write_text(page_js + "\n", encoding="utf-8")
            (page_dir / "index.html").write_text(html_text, encoding="utf-8")
            if demo_url:
                # 这一关有自己的演示站：demo.html 只做跳转，旧链接不会 404
                demo_html = DEMO_REDIRECT.format(url=esc(demo_url))
            else:
                demo_html = DEMO.format(body=body, script=script, version=VERSION,
                                        title=esc(item["name"]), sid=item["id"],
                                        defense=esc(defense), defanalysis=esc(defanalysis),
                                        verify=esc(verify), resetversion=RESET_VERSION,
                                        stepsversion=STEPS_VERSION, pagepath=f"{layer['id']}/{item['id']}")
            (page_dir / "demo.html").write_text(demo_html, encoding="utf-8")
            demo_count += 1
            made += 1

    names = {item["id"]: item["name"] for layer in data["layers"] for item in layer["items"]}
    steps_js = ("window.RANGE_STEPS = " + json.dumps(steps_out, ensure_ascii=False, indent=2) + ";\n"
                + "window.RANGE_DEFENSE = " + json.dumps(steps_def_out, ensure_ascii=False, indent=2) + ";\n"
                + "window.RANGE_NAMES = " + json.dumps(names, ensure_ascii=False, indent=2) + ";\n")
    (ATTACK / "assets" / "steps-data.js").write_text(steps_js, encoding="utf-8")
    print(f"生成 {made} 个知识点页、{demo_count} 个演示页；"
          f"缺场景：{missing or '无'}；缺步骤：{no_steps or '无'}")

def load_results() -> dict:
    """之前跑出来的判定文件还在就抄进来；没有就用 range-data.js 里的手写判定。"""
    path = ATTACK / "range-results.js"
    if not path.exists():
        return {}
    text = path.read_text(encoding="utf-8")
    start, end = text.find("{"), text.rfind("};")
    return json.loads(text[start:end + 1]).get("items", {})


if __name__ == "__main__":
    main()
