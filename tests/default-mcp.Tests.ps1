# 실행: pwsh -NoProfile -File tests/default-mcp.Tests.ps1
# 전체 설치를 실행하지 않고 임시 홈에서 6.6단계의 실제 병합 코드만 검증합니다.
param([string]$SetupScript = (Join-Path $PSScriptRoot '../windows/win-setup.ps1'))
$ErrorActionPreference = 'Stop'
$errors = $null
[System.Management.Automation.Language.Parser]::ParseFile($SetupScript, [ref]$null, [ref]$errors) | Out-Null
if ($errors) { throw ($errors | Out-String) }
$source = [IO.File]::ReadAllText((Resolve-Path $SetupScript))
$start = $source.IndexOf('Write-Step "6.6. Claude Code')
$end = $source.IndexOf('# 7. PowerShell 프로필', $start)
$block = $source.Substring($start, $end - $start)
$originalHome = $env:USERPROFILE
$originalXdg = $env:XDG_CONFIG_HOME
$testHome = Join-Path ([IO.Path]::GetTempPath()) ('mcp-test-' + [Guid]::NewGuid().ToString('N'))
function Test-Cmd { return $true }
function Write-Step { }
function Write-Ok { }
function Write-Info { }
function Write-Warn { param($Message); $script:Warnings += @($Message) }
function Assert-True { param($Value, $Message); if (-not $Value) { throw $Message } }
try {
    New-Item -ItemType Directory -Path $testHome -Force | Out-Null
    $env:USERPROFILE = $testHome
    $env:XDG_CONFIG_HOME = Join-Path $testHome '별도 config'
    $script:Warnings = @()
    Invoke-Expression $block
    Assert-True ($Warnings.Count -eq 0) '새 설정 등록 중 경고 발생'
    $claudePath = Join-Path $testHome '.claude.json'
    $claude = [IO.File]::ReadAllText($claudePath) | ConvertFrom-Json
    $names = @('cob','dart','figma','marionette','atlassian','mobbin','slack','zenhub','law-mcp','chrome-devtools','playwright')
    foreach ($name in $names) {
        Assert-True ($null -ne $claude.mcpServers.$name) "Claude MCP 누락: $name"
    }
    Assert-True ($claude.mcpServers.'chrome-devtools'.command -eq 'cmd') 'npx Windows 래핑 누락'
    Assert-True (($claude.mcpServers.dart.args -join ' ') -eq '/c dart mcp-server') 'dart Windows 래핑 누락'
    Assert-True ($claude.mcpServers.atlassian.env.JIRA_API_TOKEN -ceq '${JIRA_API_TOKEN}') 'Claude 토큰 참조 손상'
    # law-mcp 는 인증이 없는 원격 서버입니다 — 토큰·헤더·OAuth 설정 없이 주소만 저장합니다.
    Assert-True ($claude.mcpServers.'law-mcp'.type -eq 'http' -and $claude.mcpServers.'law-mcp'.url -ceq 'https://www.law.go.kr/lawmcp') 'Claude law-mcp 항목 손상'

    # 계정 정보와 개인 MCP를 보존하면서 팀의 예전 Docker 이름만 정리해야 합니다.
    $original = '{"account":"keep-me","mcpServers":{"personal":{"command":"user-server","args":[]},"mcp-atlassian":{"command":"docker","args":["run","ghcr.io/sooperset/mcp-atlassian:latest"]}}}'
    [IO.File]::WriteAllText($claudePath, $original)
    Invoke-Expression $block
    $claude = [IO.File]::ReadAllText($claudePath) | ConvertFrom-Json
    Assert-True ($claude.account -eq 'keep-me') '기존 계정 정보 손상'
    Assert-True ($claude.mcpServers.personal.command -eq 'user-server') '개인 MCP 손상'
    Assert-True ($null -eq $claude.mcpServers.'mcp-atlassian') '예전 팀 Docker 등록 중복'
    $before = [IO.File]::ReadAllText($claudePath)
    $backup = [IO.File]::ReadAllText($claudePath + '.bak')
    Invoke-Expression $block
    Assert-True ([IO.File]::ReadAllText($claudePath) -ceq $before) '재실행 시 설정 변화'
    Assert-True ([IO.File]::ReadAllText($claudePath + '.bak') -ceq $backup) '최초 백업 덮어씀'

    # 잘못된 설정 파일은 덮어쓰지 않아야 합니다.
    foreach ($invalid in @('{broken', '[]', '{"mcpServers":[]}')) {
        [IO.File]::WriteAllText($claudePath, $invalid)
        Invoke-Expression $block
        Assert-True ([IO.File]::ReadAllText($claudePath) -ceq $invalid) '잘못된 원본 설정 덮어씀'
    }
    Write-Host 'PASS: Windows 문법 · MCP 11개 · cmd 래핑 · 토큰 참조 · 설정 보존 · 멱등성 · 잘못된 원본 유지'
} finally {
    $env:USERPROFILE = $originalHome
    $env:XDG_CONFIG_HOME = $originalXdg
    Remove-Item -LiteralPath $testHome -Recurse -Force -ErrorAction SilentlyContinue
}
