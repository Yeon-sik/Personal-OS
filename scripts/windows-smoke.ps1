param([string]$Binary = "src-tauri/target/debug/Yeonsik_Note.exe")
$ErrorActionPreference = "Stop"
$executable = (Resolve-Path -LiteralPath $Binary).Path
$scratch = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ("personal-os-smoke-" + [guid]::NewGuid()))
$runtimeRoots = @("${env:ProgramFiles(x86)}\Microsoft\EdgeWebView\Application", "$env:LOCALAPPDATA\Microsoft\EdgeWebView\Application")
$runtime = Get-ChildItem -LiteralPath $runtimeRoots -Directory -ErrorAction SilentlyContinue |
    Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'msedgewebview2.exe') } |
    Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
if ($runtime) { $env:WEBVIEW2_BROWSER_EXECUTABLE_FOLDER = $runtime.FullName }
$env:APPDATA = Join-Path $scratch.FullName "Roaming"
$env:LOCALAPPDATA = Join-Path $scratch.FullName "Local"
$env:WEBVIEW2_USER_DATA_FOLDER = Join-Path $scratch.FullName "WebView"
$env:YEONSIK_NOTE_ENV = Join-Path $scratch.FullName "smoke.env"
Set-Content -LiteralPath $env:YEONSIK_NOTE_ENV -Value "SUPABASE_URL=" -Encoding ascii
$listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
$listener.Start()
$port = $listener.LocalEndpoint.Port
$listener.Stop()
$env:WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS = "--remote-debugging-port=$port"
foreach ($step in @("memo", "task", "verify")) {
    $errLog = Join-Path $scratch.FullName "$step.err"
    $app = Start-Process -FilePath $executable -WorkingDirectory $scratch.FullName -WindowStyle Hidden -PassThru -RedirectStandardError $errLog
    try {
        & node (Join-Path $PSScriptRoot "webview-smoke.mjs") $port $step
        if ($LASTEXITCODE -ne 0) {
            Get-Content -LiteralPath $errLog -Tail 12
            throw "Windows WebView test failed in $step (exited=$($app.HasExited), exit=$($app.ExitCode))"
        }
    } finally {
        if (-not $app.HasExited) { $app.Kill(); $app.WaitForExit() }
    }
    # Wait for this WebView to release the profile before the next cold start.
    for ($attempt=0; $attempt -lt 50; $attempt++) {
        try { Invoke-RestMethod "http://127.0.0.1:$port/json/version" -TimeoutSec 1 | Out-Null }
        catch { break }
        Start-Sleep -Milliseconds 150
    }
}
