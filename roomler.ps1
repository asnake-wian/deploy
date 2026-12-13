# ============================================================
# Roomler-Ultimate-Block.ps1
# Kills processes, blocks the exe (read-only folder), and 
# removes ALL startup entries (Registry, Folder, Task Scheduler).
# ============================================================

$ErrorActionPreference = "SilentlyContinue"

# 1. Verify Administrator privileges
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "ERROR: Please run PowerShell as Administrator!" -ForegroundColor Red
    Pause; exit
}

Write-Host "=== STEP 1: Stopping Roomler Processes ===" -ForegroundColor Cyan
Stop-Process -Name "roomlerd", "roomler-desktop", "roomler" -Force | Out-Null
Start-Sleep -Seconds 2

Write-Host "=== STEP 2: Locating and Blocking roomler-desktop.exe ===" -ForegroundColor Cyan
# Search Program Files for the exe or bak
$foundFiles = Get-ChildItem -Path "C:\Program Files", "C:\Program Files (x86)" -Filter "roomler-desktop.exe*" -Recurse -ErrorAction SilentlyContinue

if ($foundFiles) {
    foreach ($file in $foundFiles) {
        $targetPath = $file.FullName
        $folderPath = $targetPath -replace '\.bak$', ''
        
        # If it's an exe, rename it to bak
        if ($file.Extension -eq ".exe") {
            Rename-Item -Path $file.FullName -NewName "roomler-desktop.exe.bak" -Force
            Write-Host "Renamed $($file.Name) to .bak" -ForegroundColor Green
        }
        
        # Create a read-only folder at the original exe path to block it
        if (-not (Test-Path $folderPath -PathType Container)) {
            New-Item -Path $folderPath -ItemType Directory -Force | Out-Null
            $folder = Get-Item $folderPath
            $folder.Attributes = 'ReadOnly, Directory'
            
            # Deny execution permissions (extra security)
            icacls $folderPath /deny "Everyone:(X)" | Out-Null
            Write-Host "Blocking folder created at: $folderPath" -ForegroundColor Green
        }
    }
} else {
    Write-Host "Could not find roomler-desktop.exe. It may already be blocked." -ForegroundColor Yellow
}

Write-Host "=== STEP 3: Removing Startup Registry Keys ===" -ForegroundColor Cyan
$regPaths = @(
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"
)
foreach ($path in $regPaths) {
    if (Test-Path $path) {
        $properties = Get-ItemProperty -Path $path
        foreach ($prop in $properties.PSObject.Properties) {
            if ($prop.Name -match "roomler" -or $prop.Value -match "roomler") {
                Remove-ItemProperty -Path $path -Name $prop.Name -Force
                Write-Host "Removed Registry Startup: $($prop.Name)" -ForegroundColor Green
            }
        }
    }
}

Write-Host "=== STEP 4: Removing Startup Folder Shortcuts ===" -ForegroundColor Cyan
$startupFolders = @(
    "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup",
    "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Startup"
)
foreach ($folder in $startupFolders) {
    $shortcuts = Get-ChildItem -Path $folder -Filter "*roomler*" -ErrorAction SilentlyContinue
    foreach ($file in $shortcuts) {
        Remove-Item -Path $file.FullName -Force
        Write-Host "Removed Startup Shortcut: $($file.Name)" -ForegroundColor Green
    }
}

Write-Host "=== STEP 5: Removing Scheduled Tasks ===" -ForegroundColor Cyan
$tasks = Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -match "roomler" -or $_.Actions.Execute -match "roomler" }
foreach ($task in $tasks) {
    Unregister-ScheduledTask -TaskName $task.TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "Removed Scheduled Task: $($task.TaskName)" -ForegroundColor Green
}

Write-Host "`n========================================================" -ForegroundColor Cyan
Write-Host "SUCCESS: Roomler tray is permanently blocked and removed from startup!" -ForegroundColor Green
Write-Host "You can now restart the computer to verify." -ForegroundColor Yellow
Write-Host "========================================================" -ForegroundColor Cyan