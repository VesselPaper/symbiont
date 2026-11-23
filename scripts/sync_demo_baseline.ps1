# 把当前演示站代码同步成回滚基线。
#
# 为什么要有这一步：重置靶场环境会把 deploy\range\demos\ 按 demos-baseline\ 盖回去，
# 保证下一场演示看到的是有漏洞的版本。改完演示站代码不更新基线，
# 下一次重置就会把改动盖掉，页面又变回旧版。
#
#   .\scripts\sync_demo_baseline.ps1

$root = Split-Path -Parent $PSScriptRoot
$src = Join-Path $root 'deploy\range\demos'
$dst = Join-Path $root 'deploy\range\demos-baseline'

if (-not (Test-Path $src)) {
    Write-Host "找不到演示站目录：$src"
    exit 1
}

robocopy $src $dst /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) {
    Write-Host "同步失败，robocopy 退出码 $LASTEXITCODE"
    exit 1
}

$count = (Get-ChildItem $dst -Recurse -File).Count
Write-Host "演示站基线已同步，$count 个文件"
