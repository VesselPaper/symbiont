# 手动重置靶场环境。
#
# 为什么手动：自动重置会在讲解到一半时清数据、打断演示。
#
# 做四件事：
#   1. 网关配置还原成 deploy/range/nginx/baseline.conf。
#   2. 按关卡打「未修」补丁。补丁写在 deploy/range/scenes/<id>.json 的 unfix.gateway 里，
#      只改对应的那一行，别的保持原样，这样每个页面进来都是"一个正常网站，只有这一处没修"。
#   3. 靶站代码还原成 deploy/range/lab-baseline/app.py。
#      防守方现场改的是 deploy/range/lab/app.py，重置把它盖回去。
#   4. 重建靶标容器（SQLite 在容器 /tmp，重建即清空），reload 网关，等健康检查。
#
# 用法：
#   .\scripts\range_reset.ps1               只还原，不打补丁
#   .\scripts\range_reset.ps1 -Level csrf   还原后按 csrf.json 打未修补丁
#
# 为什么用 cmd /c 包住 docker：compose 把进度写到 stderr，PowerShell 会当错误记录，
# $ErrorActionPreference='Stop' 时脚本会被打断（交接文档里踩过）。

param(
    [switch]$Quiet,
    [string]$Level = ''
)

$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$Root = Split-Path -Parent $PSScriptRoot
$Compose = Join-Path $Root 'deploy\range\docker-compose.yml'
$EnvFile = Join-Path $Root 'deploy\.env'
$ActiveConf = Join-Path $Root 'deploy\range\nginx\default.conf'
$BaselineConf = Join-Path $Root 'deploy\range\nginx\baseline.conf'
$LabApp = Join-Path $Root 'deploy\range\lab\app.py'
$LabBaseline = Join-Path $Root 'deploy\range\lab-baseline\app.py'
$SceneDir = Join-Path $Root 'deploy\range\scenes'

function Say([string]$Text) {
    if (-not $Quiet) { Write-Host $Text }
}

function Run([string]$Command) {
    $out = cmd /c $Command 2>&1
    return [pscustomobject]@{
        Out  = (($out | Where-Object { $_ -ne $null }) -join "`n").Trim()
        Code = $LASTEXITCODE
    }
}

function Write-TextFile([string]$Path, [string]$Text) {
    # 不用 Set-Content：PowerShell 5.1 的 -Encoding utf8 会写 BOM，
    # nginx 的 conf 开头有 BOM 会解析失败。
    [System.IO.File]::WriteAllText($Path, $Text, [System.Text.UTF8Encoding]::new($false))
}

if (-not (Test-Path $Compose)) {
    Write-Host "找不到 $Compose，靶场环境没建好"
    exit 1
}

$scene = $null
if ($Level) {
    $sceneFile = Join-Path $SceneDir ($Level + '.json')
    if (Test-Path $sceneFile) {
        $scene = Get-Content $sceneFile -Raw -Encoding UTF8 | ConvertFrom-Json
    } else {
        # 还没做关卡定义的页面也会点重置按钮：缺定义就只做还原，别让按钮直接报错
        Say ("没有这一关的定义，只做还原：" + $Level)
    }
}

Push-Location $Root
try {
    $v = Run 'docker info --format "{{.ServerVersion}}"'
    if ($v.Code -ne 0 -or -not $v.Out) {
        Write-Host 'Docker 引擎没起，先打开 Docker Desktop'
        exit 1
    }

    # 1. 网关配置还原
    $gatewayChanged = $false
    if ((Test-Path $BaselineConf) -and (Test-Path $ActiveConf)) {
        if ((Get-FileHash $ActiveConf).Hash -ne (Get-FileHash $BaselineConf).Hash) {
            Copy-Item $BaselineConf $ActiveConf -Force
            $gatewayChanged = $true
        }
    }

    # 2. 按关打未修补丁
    if ($scene) {
        Say ("关卡：" + $scene.name)
        $patches = @($scene.unfix.gateway)
        if ($patches.Count -gt 0) {
            $conf = [System.IO.File]::ReadAllText($ActiveConf, [System.Text.UTF8Encoding]::new($false))
            foreach ($p in $patches) {
                if ($p -and $p.find -and $conf.Contains($p.find)) {
                    $conf = $conf.Replace($p.find, $p.replace)
                    $gatewayChanged = $true
                    Say ("已改坏：" + $p.note)
                }
            }
            Write-TextFile $ActiveConf $conf
        }
        if ($scene.unfix.note) { Say ("本关未修的一处：" + $scene.unfix.note) }
    }
    if ($gatewayChanged) { Say '网关配置已按本关调整' } else { Say '网关配置未变' }

    # 2.5 数据类关卡：把数据库接到攻击段上，等价于安全组配错；别的关一律摘掉
    $dbLevels = @('direct-db', 'plain-save', 'default-pass', 'enum-users', 'container-user')
    $dbOnAttack = (Run 'docker network inspect range_attack --format "{{json .Containers}}"').Out -match 'range-db'
    if ($Level -and ($dbLevels -contains $Level)) {
        if (-not $dbOnAttack) {
            Run 'docker network connect --ip 10.20.10.41 range_attack range-db' | Out-Null
        }
        # 弱口令账号和明文口令表可能被前面演示删过，重置时补回来
        $initSql = Join-Path $Root 'deploy\range\db\range-init.sql'
        if (Test-Path $initSql) {
            $rootPw = (Select-String -Path $EnvFile -Pattern '^MYSQL_ROOT_PASSWORD=').Line -replace '^MYSQL_ROOT_PASSWORD=', ''
            Run ('docker cp "{0}" range-db:/tmp/range.sql' -f $initSql) | Out-Null
            Run ('docker exec -e MYSQL_PWD={0} range-db sh -c "mysql -uroot --default-character-set=utf8mb4 < /tmp/range.sql"' -f $rootPw) | Out-Null
        }
        # 报名业务的种子数据也回到起点：拖库演示会留下陌生账号，清掉才算重放同一场
        $bizSql = Join-Path $Root 'deploy\range\db\range-biz-reset.sql'
        if (Test-Path $bizSql) {
            $rootPw = (Select-String -Path $EnvFile -Pattern '^MYSQL_ROOT_PASSWORD=').Line -replace '^MYSQL_ROOT_PASSWORD=', ''
            Run ('docker cp "{0}" range-db:/tmp/range-biz.sql' -f $bizSql) | Out-Null
            Run ('docker exec -e MYSQL_PWD={0} range-db sh -c "mysql -uroot --default-character-set=utf8mb4 < /tmp/range-biz.sql"' -f $rootPw) | Out-Null
            Say '报名数据已回到种子状态'
        }
        Say '数据库已接到攻击段，弱口令账号已就位'
    } elseif ($dbOnAttack) {
        Run 'docker network disconnect range_attack range-db' | Out-Null
        Say '数据库已从攻击段摘掉'
    }

    # 3. 靶站代码还原
    if ((Test-Path $LabBaseline) -and (Test-Path $LabApp)) {
        if ((Get-FileHash $LabApp).Hash -ne (Get-FileHash $LabBaseline).Hash) {
            Copy-Item $LabBaseline $LabApp -Force
            Say '靶站代码已还原'
        } else {
            Say '靶站代码未变'
        }
    }

    # 3.3 演示站代码还原。防守方现场改的是 deploy/range/demos/<关卡>/ 下的 app.py、templates、static，
    #     和靶站一样留一份基线，重置时按基线整个盖回去；
    #     否则下一场进来看的就是已经修好的站，演示不出漏洞。
    $DemoBaseline = Join-Path $Root 'deploy\range\demos-baseline'
    $DemoLive = Join-Path $Root 'deploy\range\demos'
    if ((Test-Path $DemoBaseline) -and (Test-Path $DemoLive)) {
        $restored = @()
        foreach ($file in Get-ChildItem $DemoBaseline -Recurse -File) {
            $rel = $file.FullName.Substring($DemoBaseline.Length).TrimStart('\')
            $live = Join-Path $DemoLive $rel
            $same = (Test-Path $live) -and ((Get-FileHash $live).Hash -eq (Get-FileHash $file.FullName).Hash)
            if (-not $same) {
                $parent = Split-Path $live -Parent
                if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
                Copy-Item $file.FullName $live -Force
                $restored += $rel
            }
        }
        if ($restored.Count -gt 0) { Say ('演示站代码已还原：' + ($restored -join '、')) }
        else { Say '演示站代码未变' }
    }

    # 3.2 演示站：只处理本关这一台。其余演示站平时是停的，不去动它们
    $demoService = ''
    if ($scene) { $demoService = $scene.demo_service }
    if ($demoService) {
        $build = Run ('docker compose --env-file "{0}" -f "{1}" build {2}' -f $EnvFile, $Compose, $demoService)
        if ($build.Code -eq 0) { Say '演示站镜像已重新构建' } else { Say '演示站没有需要重建的镜像' }
        # 演示站的代码是挂进容器的，进程里跑的还是启动时那份；正在跑就得重建容器才算还原。
        # 没在跑的不拉起，等打开这一关时再说。
        $demoContainer = 'range-' + $demoService
        $demoRunning = (Run ('docker ps --filter "name={0}" --format "{{{{.Names}}}}"' -f $demoContainer)).Out
        if ($demoRunning -match [regex]::Escape($demoContainer)) {
            $recreate = Run ('docker compose --env-file "{0}" -f "{1}" up -d --force-recreate {2}' -f $EnvFile, $Compose, $demoService)
            if ($recreate.Code -eq 0) { Say '演示站容器已按还原后的代码重建' } else { Say $recreate.Out }
        }
    }

    # 3.5 后端代码还原。robocopy /MIR 会顺带清掉 __pycache__，
    #     退出码 0 表示没有变化，1 表示有文件被覆盖，需要重启后端才会生效。
    $BackendApp = Join-Path $Root 'deploy\range\backend\app'
    $BackendBaseline = Join-Path $Root 'deploy\range\backend-baseline\app'
    if ((Test-Path $BackendApp) -and (Test-Path $BackendBaseline)) {
        $null = cmd /c ('robocopy "{0}" "{1}" /MIR /NFL /NDL /NJH /NJS /NP' -f $BackendBaseline, $BackendApp)
        $copyCode = $LASTEXITCODE
        if ($copyCode -eq 1) {
            Run 'docker restart range-backend' | Out-Null
            Say '后端代码已还原并重启'
        } elseif ($copyCode -le 7) {
            Say '后端代码未变'
        } else {
            Say ('后端代码还原失败，robocopy 退出码 ' + $copyCode)
        }
    }

    # 3.9 请求走私：这一关有自己的旧版链路（代理 + 后端），只在这一关启动。
    #     其它关一律停掉，避免上一关留下的旧组件影响下一关。
    if ($Level -eq 'smuggling') {
        $legacy = Run ('docker compose --env-file "{0}" -f "{1}" --profile smuggling up -d --build smuggling-legacy' -f $EnvFile, $Compose)
        if ($legacy.Code -eq 0) { Say '旧版链路已启动（本关专用代理 + 后端）' }
        else { Say ('旧版链路启动失败：' + $legacy.Out) }
    } else {
        $running = docker ps --filter name=range-smuggling-legacy --format "{{.Names}}"
        if ($running) {
            $stop = Run ('docker compose --env-file "{0}" -f "{1}" --profile smuggling stop smuggling-legacy' -f $EnvFile, $Compose)
            if ($stop.Code -eq 0) { Say '上一关的旧版链路已回收' }
            else { Say ('旧版链路回收失败：' + $stop.Out) }
        }
    }

    # 3.8 容器权限：只有这一关把 docker socket 挂进后端容器，别的关一律摘掉。
    #     挂的是业务容器而不是攻击机：真实事故是业务容器配错，攻击者先拿到它的执行权限再逃逸。
    $SocketOverride = Join-Path $Root 'deploy\range\docker-compose.container-user.yml'
    $SocketMounted = (docker inspect -f '{{json .Mounts}}' range-backend 2>$null) -match 'docker.sock'
    if ($Level -eq 'container-user') {
        # 无条件重建：只看有没有 socket 会漏掉「挂上了但用户不是 root」的半坏状态
        $mount = Run ('docker compose --env-file "{0}" -f "{1}" -f "{2}" up -d --force-recreate backend' -f $EnvFile, $Compose, $SocketOverride)
        if ($mount.Code -eq 0) { Say '后端容器已挂上 docker socket 并以 root 运行（本关的错配）' }
        else { Say ('挂载失败：' + $mount.Out) }
    } elseif ($SocketMounted) {
        $unmount = Run ('docker compose --env-file "{0}" -f "{1}" up -d --force-recreate backend' -f $EnvFile, $Compose)
        if ($unmount.Code -eq 0) { Say 'docker socket 已从后端容器摘掉' }
        else { Say ('摘除失败：' + $unmount.Out) }
    }

    # 3.7 直连源站：只有这一关把后端端口发布到宿主机，别的关一律不发布。
    #     做法是叠加一份 override 再重建后端容器，端口随容器走，不用改主 compose。
    $OriginOverride = Join-Path $Root 'deploy\range\docker-compose.direct-origin.yml'
    $BackendPortPublished = (Run 'docker port range-backend').Out
    if ($Level -eq 'direct-origin') {
        if (-not $BackendPortPublished) {
            $pub = Run ('docker compose --env-file "{0}" -f "{1}" -f "{2}" up -d --force-recreate backend' -f $EnvFile, $Compose, $OriginOverride)
            if ($pub.Code -eq 0) { Say '后端端口已发布到宿主机 127.0.0.1:18083（本关的错配）' }
            else { Say ('后端端口发布失败：' + $pub.Out) }
        }
    } elseif ($BackendPortPublished) {
        $unpub = Run ('docker compose --env-file "{0}" -f "{1}" up -d --force-recreate backend' -f $EnvFile, $Compose)
        if ($unpub.Code -eq 0) { Say '后端端口已收回，不再发布到宿主机' }
        else { Say ('后端端口收回失败：' + $unpub.Out) }
    }

    # 3.6 关卡自带的清理 SQL（打到项目后端的关卡用它清演示数据）
    if ($scene -and $scene.reset_sql) {
        $envMap = @{}
        foreach ($line in Get-Content $EnvFile -Encoding UTF8) {
            if ($line -match '^([A-Z_]+)=(.*)$') { $envMap[$Matches[1]] = $Matches[2] }
        }
        $sqlCmd = 'docker exec -e MYSQL_PWD=' + $envMap['MYSQL_PASSWORD'] + ' range-db mysql -u' +
                  $envMap['MYSQL_USER'] + ' -N -B -e "' + $scene.reset_sql + '" ' + $envMap['MYSQL_DATABASE']
        $sqlRun = Run $sqlCmd
        if ($sqlRun.Code -eq 0) { Say '后端演示数据已清空' } else { Say ('后端数据清空失败：' + $sqlRun.Out) }
    }

    # 4. 重建靶标
    Say '重建靶标容器（清空领取记录和昵称）'
    $up = Run ('docker compose --env-file "{0}" -f "{1}" up -d --force-recreate victim-site' -f $EnvFile, $Compose)
    if ($up.Code -ne 0) {
        Write-Host $up.Out
        Write-Host '靶标重建失败'
        exit 1
    }

    # 5. 网关生效：配置改过就重启。
    #    为什么不用 reload：limit_req_zone 的 key 和大小只在启动时建共享内存，
    #    reload 会沿用旧的那块，限流键改了对运行中的网关不起作用。
    if ($gatewayChanged) {
        Run 'docker restart range-gateway' | Out-Null
        Start-Sleep -Seconds 3
    } else {
        Run 'docker exec range-gateway nginx -s reload' | Out-Null
    }

    # 5.5 这一关如果带自己的演示站，把它的数据库清回种子状态
    if ($scene -and $scene.demo_service) {
        $demoContainer = 'range-' + $scene.demo_service
        # 演示站平时是停的，清数据得先起来；用完再按原状停回去
        $running = (Run ('docker ps --filter "name={0}" --format "{{{{.Names}}}}"' -f $demoContainer)).Out
        $wasRunning = $running -match [regex]::Escape($demoContainer)
        if (-not $wasRunning) {
            Run ('docker start ' + $demoContainer) | Out-Null
            Start-Sleep -Seconds 3
        }
        $resetUrl = ''
        if ($scene.demo_url) {
            # 只取端口，主机固定 127.0.0.1：localhost 可能先解析到 ::1，而演示站只绑了 IPv4
            $port = ([uri]$scene.demo_url).Port
            $resetUrl = 'http://127.0.0.1:' + $port + '/__reset'
        }
        $cleared = $false
        if ($resetUrl) {
            for ($i = 0; $i -lt 20; $i++) {
                try {
                    Invoke-RestMethod -Uri $resetUrl -Method Post -TimeoutSec 5 | Out-Null
                    $cleared = $true
                    break
                } catch { Start-Sleep -Milliseconds 500 }
            }
        }
        if ($cleared) { Say ("演示数据已清空：" + $resetUrl) } else { Say ("演示数据没清掉，手动打开 " + $resetUrl) }
        if (-not $wasRunning) {
            Run ('docker stop ' + $demoContainer) | Out-Null
            Say '演示站已停回原状'
        }
    }

    # 5.8 攻击机回滚：重建容器，写进去的文件和跑着的服务一起回到初始状态。
    #     socket 挂的是后端容器，跟攻击机无关，这里不需要叠任何 override。
    $att = Run ('docker compose --env-file "{0}" -f "{1}" up -d --force-recreate attacker' -f $EnvFile, $Compose)
    if ($att.Code -eq 0) { Say '攻击机已回滚' } else { Write-Host $att.Out }

    # 6. 等靶标健康
    Say '等靶标就绪'
    $healthy = $false
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Seconds 1
        $h = Run 'docker inspect -f "{{.State.Health.Status}}" range-victim-site'
        if ($h.Out -match 'healthy') { $healthy = $true; break }
        if ($h.Out -match 'unhealthy') { break }
    }
    if (-not $healthy) {
        Write-Host '靶标 40 秒内没起来，看 docker logs range-victim-site'
        exit 1
    }

    $state = Run 'docker exec range-victim-site python -c "import urllib.request;print(urllib.request.urlopen(''http://127.0.0.1:8000/reward/state'',timeout=3).read().decode())"'
    # 7. 演示站：先全部停掉，再把本关这一台重新拉起来。
    #    先停再起是必须的：停掉保证别的关不会留在台面上，重起保证正在看的页面还能打开，
    #    而且起来的是刚还原好的代码，不是重置前那个进程。
    $leftovers = docker ps --filter name=range-demo- --format "{{.Names}}"
    $stopped = @()
    foreach ($name in $leftovers) {
        if ($name) { Run ('docker stop ' + $name) | Out-Null; $stopped += $name }
    }
    if ($stopped.Count -gt 0) { Say ('已停掉演示站：' + ($stopped -join '、')) }
    if ($demoService) {
        $restart = Run ('docker compose --env-file "{0}" -f "{1}" --profile demo up -d --force-recreate {2}' -f $EnvFile, $Compose, $demoService)
        if ($restart.Code -eq 0) { Say ('演示站已按还原后的代码重新启动：' + $demoService) }
        else { Say ('演示站重启失败：' + $restart.Out) }
    }

    Say ''
    Say '环境已重置'
    if ($state.Code -eq 0) { Say ("靶标领取状态：" + $state.Out) }
} finally {
    Pop-Location
}
