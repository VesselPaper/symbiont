param([switch]$NoBrowser)

# 双击启动器：Docker 没起就先起 Docker，靶场没起就跑 range_up，最后打开检测指南。
# 已经在跑的时候只做一次探测就开浏览器，不重复拉容器。
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$Root = Split-Path -Parent $PSScriptRoot
$RangeUrl = 'http://127.0.0.1:18080/attack/'
$StatusUrl = 'http://127.0.0.1:18082/status'

function Test-Url {
    param([string]$Url, [int]$Timeout = 3)
    try {
        $r = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec $Timeout
        return $r.StatusCode -eq 200
    } catch {
        return $false
    }
}

function Wait-Url {
    param([string]$Url, [int]$Seconds)
    for ($i = 0; $i -lt $Seconds; $i++) {
        if (Test-Url $Url 2) { return $true }
        Start-Sleep -Seconds 1
    }
    return $false
}

function Open-Range {
    if ($NoBrowser) {
        Write-Host "未打开浏览器（-NoBrowser）：$RangeUrl"
        return
    }
    Write-Host "打开 $RangeUrl"
    Start-Process $RangeUrl
}

try {
    Write-Host "检查靶场是否已经在跑……"
    if ((Test-Url $RangeUrl) -and (Test-Url $StatusUrl)) {
        Write-Host "靶场和演示服务都已经在跑。"
        Open-Range
        exit 0
    }

    $docker = Get-Command docker -ErrorAction SilentlyContinue
    if (-not $docker) {
        throw "找不到 docker 命令。先装 Docker Desktop 再双击。"
    }

    & docker info --format '{{.ServerVersion}}' 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) {
        $candidates = @()
        if ($env:ProgramFiles) {
            $candidates += (Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe')
        }
        if (${env:ProgramFiles(x86)}) {
            $candidates += (Join-Path ${env:ProgramFiles(x86)} 'Docker\Docker\Docker Desktop.exe')
        }
        if ($env:LOCALAPPDATA) {
            $candidates += (Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop\Docker Desktop.exe')
            $candidates += (Join-Path $env:LOCALAPPDATA 'Docker\Docker Desktop.exe')
        }
        $exe = $candidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
        if (-not $exe) {
            throw "Docker 没起，也没找到 Docker Desktop.exe。手动打开 Docker Desktop 再双击一次。"
        }
        Write-Host "Docker 没起，先启动 Docker Desktop……"
        Start-Process $exe
        $ready = $false
        for ($i = 0; $i -lt 90; $i++) {
            Start-Sleep -Seconds 2
            & docker info --format '{{.ServerVersion}}' 2>$null | Out-Null
            if ($LASTEXITCODE -eq 0) { $ready = $true; break }
            if ($i % 5 -eq 0) { Write-Host "  等 Docker 引擎起来……" }
        }
        if (-not $ready) {
            throw "Docker 等了大约 3 分钟还没起来，看托盘图标是不是卡住了。"
        }
    }

    Write-Host "启动靶场（第一次会慢一点）……"
    # 用子进程跑 range_up：它内部会把 docker compose 的 stderr 收起来，
    # 如果在本进程里继承 ErrorActionPreference=Stop，那行 “Container ... Running”
    # 会被 PowerShell 当成终止错误，明明 compose 成功也会把启动器打断。
    $rangeUp = Join-Path $Root 'scripts\range_up.ps1'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $rangeUp
    if ($LASTEXITCODE -ne 0) {
        throw "range_up.ps1 返回 $LASTEXITCODE，看上面的输出。"
    }

    if (-not (Wait-Url $RangeUrl 30)) {
        throw "靶场页面 30 秒内没起来，检查 18080 端口。"
    }
    if (-not (Wait-Url $StatusUrl 20)) {
        throw "演示服务 20 秒内没起来，看 tmp\range_control.err.log。"
    }
    Write-Host "就绪。"
    Open-Range
    exit 0
} catch {
    Write-Host ""
    Write-Host "启动失败：$($_.Exception.Message)" -ForegroundColor Red
    if (-not $NoBrowser) {
        Read-Host "按回车关闭窗口" | Out-Null
    }
    exit 1
}
