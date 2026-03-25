# ============================================================
# setup.ps1 — Windows 10 VM first-boot configuration
# Runs automatically via autounattend.xml FirstLogonCommands
# Log: C:\Windows\Temp\setup.log
# ============================================================
$ErrorActionPreference = "Continue"
$NfsServer = "192.168.100.1"
$NfsShare  = "/srv/shared"

function Write-Step { param($msg) Write-Host "`n==> $msg" }

# ── 1. Enable IIS ─────────────────────────────────────────────
Write-Step "Enabling IIS Web Server"
$features = @(
    "IIS-WebServerRole",
    "IIS-WebServer",
    "IIS-CommonHttpFeatures",
    "IIS-StaticContent",
    "IIS-DefaultDocument"
)
foreach ($f in $features) {
    Enable-WindowsOptionalFeature -Online -FeatureName $f -All -NoRestart -ErrorAction SilentlyContinue
}
Start-Sleep -Seconds 5

# ── 2. Enable NFS Client ──────────────────────────────────────
Write-Step "Enabling NFS Client"
Enable-WindowsOptionalFeature -Online -FeatureName "ServicesForNFS-ClientOnly" -All -NoRestart -ErrorAction SilentlyContinue
Enable-WindowsOptionalFeature -Online -FeatureName "ClientForNFS-Infrastructure" -All -NoRestart -ErrorAction SilentlyContinue

# ── 3. Configure WinRM for Ansible ────────────────────────────
Write-Step "Configuring WinRM"
try {
    winrm quickconfig -q -force
    winrm set winrm/config/service '@{AllowUnencrypted="true"}'
    winrm set winrm/config/service/auth '@{Basic="true"}'
    Set-Service -Name WinRM -StartupType Automatic
    Start-Service WinRM -ErrorAction SilentlyContinue

    # Firewall rule for Ansible (port 5985)
    if (-not (Get-NetFirewallRule -Name "WinRM-HTTP-In" -ErrorAction SilentlyContinue)) {
        New-NetFirewallRule -Name "WinRM-HTTP-In" `
            -DisplayName "WinRM HTTP (Ansible)" `
            -Protocol TCP -LocalPort 5985 `
            -Direction Inbound -Action Allow -Profile Any
    }
    Write-Host "WinRM configured."
} catch {
    Write-Host "WinRM config warning: $_"
}

# ── 4. Create web info page ───────────────────────────────────
Write-Step "Creating web info page"

# Wait a moment for IIS to be ready
Start-Sleep -Seconds 10

$ip = (Get-NetIPAddress -AddressFamily IPv4 |
       Where-Object { $_.IPAddress -notmatch "^127\." -and $_.IPAddress -notmatch "^169\." } |
       Select-Object -First 1).IPAddress

$html = @"
<!DOCTYPE html><html><head><title>Windows 10 VM</title>
<style>
  body { font-family: monospace; max-width:600px; margin:2em auto; padding:1em; background:#0a0a0a; color:#00ff7f; }
  h1 { color:#00bfff; }
  ul { list-style:none; padding:0; }
  li { padding:.3em 0; border-bottom:1px solid #222; }
</style></head><body>
<h1>&#x1F4BB; Windows 10 VM</h1><ul>
<li>Hostname: <b>$env:COMPUTERNAME</b></li>
<li>IP: <b>$ip</b></li>
<li>OS: <b>$([System.Environment]::OSVersion.VersionString)</b></li>
<li>Architecture: <b>$env:PROCESSOR_ARCHITECTURE</b></li>
</ul></body></html>
"@

$wwwroot = "C:\inetpub\wwwroot"
if (-not (Test-Path $wwwroot)) { New-Item -ItemType Directory -Path $wwwroot -Force | Out-Null }
Set-Content -Path "$wwwroot\index.html" -Value $html -Encoding UTF8

# ── 5. Mount NFS share ────────────────────────────────────────
Write-Step "Mounting NFS share"
try {
    $mountResult = & cmd /c "mount -o anon ${NfsServer}:${NfsShare} Z: 2>&1"
    Write-Host "Mount result: $mountResult"

    # Persist mount across reboots via startup registry key
    $regPath = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"
    Set-ItemProperty -Path $regPath `
        -Name "MountNFSShare" `
        -Value "cmd /c mount -o anon ${NfsServer}:${NfsShare} Z:"
    Write-Host "NFS mount persisted in registry."
} catch {
    Write-Host "NFS mount warning: $_"
}

# ── 6. Disable auto-logon after first run ────────────────────
Write-Step "Disabling auto-logon"
$regLogon = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon"
Set-ItemProperty -Path $regLogon -Name "AutoAdminLogon" -Value "0" -ErrorAction SilentlyContinue

Write-Host "`n==> Setup complete. Check C:\Windows\Temp\setup.log for details."
