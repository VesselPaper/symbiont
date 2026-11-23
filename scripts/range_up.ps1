# 靶场演示环境，一条命令起齐。
#
#   .\scripts\range_up.ps1        起靶场（网关、后端、数据库、靶站、攻击机、六个演示站、演示页）
#   .\scripts\range_up.ps1 -Down  全停
#
# 起好之后打开 http://127.0.0.1:18080/attack/

param([switch]$Down)

$Root = Split-Path -Parent $PSScriptRoot
Push-Location $Root

# 全部服务都在 deploy/range/docker-compose.yml 里，演示页服务器也在里面。
$Compose = @("--env-file", "deploy/.env", "-f", "deploy/range/docker-compose.yml")

# 控制服务用哪个解释器：优先 PATH 里的 python，换台机器也能起；没有就退回本机自带的那个。
$PyCmd = Get-Command python -ErrorAction SilentlyContinue
if ($PyCmd) {
    $Py = $PyCmd.Source
} elseif (Test-Path "C:\Users\TIME\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe") {
    $Py = "C:\Users\TIME\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe"
} else {
    Write-Host "没找到 python，控制服务起不来；装一个 Python 或把路径写进本脚本"
    exit 1
}

function Stop-Control {
    $conn = Get-NetTCPConnection -LocalPort 18082 -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $conn) { return }
    $proc = Get-CimInstance Win32_Process -Filter "ProcessId=$($conn.OwningProcess)" -ErrorAction SilentlyContinue
    if ($proc -and $proc.CommandLine -match 'range_control\.py') {
        Stop-Process -Id $conn.OwningProcess -Force -ErrorAction SilentlyContinue
        Write-Host "演示服务已停"
    } else {
        # 18082 被别的程序占着时不能按端口盲杀，否则会误伤别人的进程
        Write-Host "18082 被别的进程占着，不动它：$($proc.CommandLine)"
    }
}

# docker compose 把进度写到 stderr，直接跑时 PowerShell 会把每一行当红色报错打出来。
function Invoke-Compose {
    param([string[]]$ComposeArgs)
    $out = & docker compose @ComposeArgs 2>&1
    if ($LASTEXITCODE -ne 0) {
        $out | Write-Host
        Write-Host ""
        Write-Host "上面这条没跑通：docker compose $($ComposeArgs -join ' ')"
        exit 1
    }
}

if ($Down) {
    Stop-Control
    Invoke-Compose ($Compose + @("down"))
    Pop-Location
    exit 0
}

$dockerVersion = docker info --format '{{.ServerVersion}}' 2>$null
if ($LASTEXITCODE -ne 0 -or -not $dockerVersion) {
    Write-Host "Docker 没起，先把 Docker Desktop 打开再跑这条"
    Pop-Location
    exit 1
}

Write-Host "起靶场（网关、后端、数据库、靶站、攻击机、六个演示站、演示页）"
Invoke-Compose ($Compose + @("up", "-d"))

# 已经在跑就不再起第二个，避免端口被占
New-Item -ItemType Directory -Path (Join-Path $Root "tmp") -Force | Out-Null
if (-not (Get-NetTCPConnection -LocalPort 18082 -State Listen -ErrorAction SilentlyContinue)) {
    Start-Process -FilePath $Py -ArgumentList "scripts\range_control.py" -WorkingDirectory $Root `
        -WindowStyle Hidden `
        -RedirectStandardOutput (Join-Path $Root "tmp\range_control.log") `
        -RedirectStandardError (Join-Path $Root "tmp\range_control.err.log")
    Start-Sleep -Seconds 2
}

# 起没起来要看 /status，不能只 sleep 两秒就当成功
$controlOk = $false
for ($i = 0; $i -lt 12; $i++) {
    try {
        $status = Invoke-RestMethod -Uri "http://127.0.0.1:18082/status" -TimeoutSec 2
        if ($status.ok) { $controlOk = $true; break }
    } catch {
        Start-Sleep -Milliseconds 500
    }
}
if (-not $controlOk) {
    Write-Host "演示服务没起来，看 tmp\range_control.err.log"
    Pop-Location
    exit 1
}

Write-Host ""
Write-Host "靶场：http://127.0.0.1:18080/attack/"
Write-Host "网关：https://localhost/"
Write-Host "演示站：http://127.0.0.1:19001/ 到 19006"
Write-Host "演示服务：http://127.0.0.1:18082/status"
Pop-Location
