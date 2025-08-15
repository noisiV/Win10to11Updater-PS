# Define Paths
$Win11SetupPath = "\\server\share"  # Update path with iso location 
#This above share is the only edit you will need to make to this script
$LogPath = "C:\Windows\Temp\Win11Upgrade.log"
$SetupExe = "$Win11SetupPath\setup.exe"

# Setup.exe Check 
if (!(Test-Path $SetupExe)) {
    Write-Output "FAILURE: setup.exe not found at $SetupExe. Check Path and try again" | Out-File -Append $LogPath
    Exit 1
}

# Check if upgrade is already in progress
$SetupProcess = Get-Process -Name "setup" -ErrorAction SilentlyContinue
if ($SetupProcess) {
    Write-Output "FAILURE: Setup is already in progress. " | Out-File -Append $LogPath
    Exit 0
}

Write-Output "Beginning Win 11 Upgrade..." | Out-File -Append $LogPath

# Run Setup.exe silently
Start-Process -FilePath $SetupExe -ArgumentList "/auto upgrade /quiet /noreboot /dynamicupdate disable /eula accept /compat ignorewarning /migratedrivers all /showoobe none" -NoNewWindow -Wait

# setup.exe monitoring for hung processes
$TimeoutMinutes = 180  # timeout limit to prevent looping hang
$StartTime = Get-Date

while ($true) {
    $SetupProcess = Get-Process -Name "setup" -ErrorAction SilentlyContinue
    if (!$SetupProcess) {
        Write-Output "Win 11 upgrade process has completed or exited." | Out-File -Append $LogPath
        Break
    }

    # Check if setup is stuck for too long
    $ElapsedMinutes = (New-TimeSpan -Start $StartTime -End (Get-Date)).TotalMinutes
    if ($ElapsedMinutes -ge $TimeoutMinutes) {
        Write-Output "WARNING: Win 11 upgrade process appears to be hung. Attempting to restart setup.exe." | Out-File -Append $LogPath
        Stop-Process -Name "setup" -Force
        Start-Sleep -Seconds 10
        Start-Process -FilePath $SetupExe -ArgumentList "/auto upgrade /quiet /noreboot /dynamicupdate disable /eula accept /compat ignorewarning /migratedrivers all /showoobe none" -NoNewWindow -Wait
        $StartTime = Get-Date  # Reset timer
    }

    Start-Sleep -Seconds 60  # Check every minute
}

# Ensure Upgrade Was Successful
$OSVersion = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion").ReleaseId
if ($OSVersion -ge 22000) {
    Write-Output "Win 11 upgrade was successful. Beginning clean up of installation files..." | Out-File -Append $LogPath
    
    # Remove installation files
    Remove-Item -Path $Win11SetupPath -Recurse -Force -ErrorAction SilentlyContinue
    Write-Output "Installation files were deleted successfully." | Out-File -Append $LogPath
    
    # Reboot system
    Write-Output "Rebooting the system in 30 seconds..." | Out-File -Append $LogPath
    Start-Sleep -Seconds 30
    Restart-Computer -Force
} else {
    Write-Output "FAILURE: Win 11 upgrade failed. Please check logs." | Out-File -Append $LogPath
    Exit 1
}
