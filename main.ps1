# SSH Tunnel Monitor - Main Entry Point
# Monitors SSH tunnel connection with System Tray integration
# v4.1 - SOCKS Proxy Edition: Fixed process leak

# -----------------------------------------------------------------------------
# STA Mode Check - CRITICAL for System.Windows.Forms
# If not running in STA mode, restart self with -STA flag
# -----------------------------------------------------------------------------
if ([System.Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
    # Restart script in STA mode
    Start-Process powershell.exe -ArgumentList "-STA", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $PSCommandPath
    exit
}

# -----------------------------------------------------------------------------
# Import Configuration and Functions
# -----------------------------------------------------------------------------
. "$PSScriptRoot\config.ps1"
. "$PSScriptRoot\functions.ps1"

# -----------------------------------------------------------------------------
# Global Variables
# -----------------------------------------------------------------------------
$script:TunnelProcess = $null
$script:LastConnectionState = $null
$script:Running = $true
$script:NotifyIcon = $null

# -----------------------------------------------------------------------------
# Cleanup Handler (Context Menu Exit, Ctrl+C, Close)
# -----------------------------------------------------------------------------
$cleanupAction = {
    Write-Host "`n`nStopping SSH Tunnel Monitor..." -ForegroundColor Yellow
    Write-Log "Received shutdown signal" "WARN"
    
    # Stop tunnel if running
    if ($script:TunnelProcess) {
        Stop-SshTunnel -process $script:TunnelProcess
    }
    
    # Dispose tray icon
    if ($script:NotifyIcon) {
        Dispose-Tray -notifyIcon $script:NotifyIcon
    }
    
    Write-Log "SSH Tunnel Monitor stopped" "INFO"
    $script:Running = $false
    
    # Exit application
    [System.Windows.Forms.Application]::Exit()
}

# Register cleanup handlers
Register-EngineEvent -SourceIdentifier PowerShell.Exiting -Action $cleanupAction | Out-Null

# Note: Console Ctrl+C handling is not available when running without console
# Exit via tray icon context menu is the primary method

# -----------------------------------------------------------------------------
# Pre-flight Checks
# -----------------------------------------------------------------------------
Write-Host "=== SSH Tunnel Monitor v4.1 (SOCKS Proxy) ===" -ForegroundColor Cyan
Write-Host "Checking components..." -ForegroundColor Gray

# Check plink availability
if (!(Test-PlinkAvailable)) {
    $errorMsg = "plink.exe not found. Ensure PuTTY is installed and added to PATH."
    Write-Host $errorMsg -ForegroundColor Red
    Write-Log $errorMsg "ERROR"
    
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.MessageBox]::Show($errorMsg, "SSH Tunnel Monitor - Error", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error)
    exit 1
}
Write-Host "[OK] plink.exe available" -ForegroundColor Green

# Check key file exists
if (!(Test-KeyFileExists)) {
    $errorMsg = "Key file not found: $KEY_PATH"
    Write-Host $errorMsg -ForegroundColor Red
    Write-Log $errorMsg "ERROR"
    
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.MessageBox]::Show($errorMsg, "SSH Tunnel Monitor - Error", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error)
    exit 1
}
Write-Host "[OK] Key found: $KEY_PATH" -ForegroundColor Green

# Check icon files exist
if (!(Test-Path $ICON_CONNECTED)) {
    Write-Host "[WARN] Green icon not found: $ICON_CONNECTED" -ForegroundColor Yellow
    Write-Log "Green icon not found: $ICON_CONNECTED" "WARN"
}
if (!(Test-Path $ICON_DISCONNECTED)) {
    Write-Host "[WARN] Red icon not found: $ICON_DISCONNECTED" -ForegroundColor Yellow
    Write-Log "Red icon not found: $ICON_DISCONNECTED" "WARN"
}

Write-Host "`nStarting monitor..." -ForegroundColor Gray
Write-Host "Check system tray for status icon" -ForegroundColor DarkGray
Write-Host "Press Ctrl+C to stop`n" -ForegroundColor DarkGray

Write-Log "SSH Tunnel Monitor started" "INFO"

# -----------------------------------------------------------------------------
# Initialize System Tray - DEFAULT STATE IS RED (Initializing)
# -----------------------------------------------------------------------------
$script:NotifyIcon = Initialize-Tray
Update-TrayStatus -notifyIcon $script:NotifyIcon -status 'connecting'
Write-Log "Status: Initializing..." "INFO"

# -----------------------------------------------------------------------------
# Main Monitoring Loop
# v4.1 FIX: Prevents process leak by properly cleaning up failed processes
# -----------------------------------------------------------------------------
while ($script:Running) {
    try {
        # Process Windows Forms events (keeps context menu responsive)
        [System.Windows.Forms.Application]::DoEvents()
        
        # Start tunnel if not running
        if (!$script:TunnelProcess -or $script:TunnelProcess.HasExited) {
            # FIX: Clean up old process reference to prevent leaks
            if ($script:TunnelProcess -and $script:TunnelProcess.HasExited) {
                try {
                    $script:TunnelProcess.Dispose()
                }
                catch {}
                $script:TunnelProcess = $null
            }
            
            # FIX: Kill any orphan plink processes on our port before starting new
            try {
                $orphans = Get-Process plink -ErrorAction SilentlyContinue | Where-Object {
                    $_.CommandLine -like "*-D $($script:LOCAL_PORT)*" -and $_.Id -ne $PID
                }
                if ($orphans) {
                    Write-Log "Killing $($orphans.Count) orphan plink process(es)" "WARN"
                    $orphans | Stop-Process -Force -ErrorAction SilentlyContinue
                    Start-Sleep -Milliseconds 200
                }
            }
            catch {}
            
            # CRITICAL: Set icon to RED + "Connecting..." before attempting connection
            if ($script:LastConnectionState -ne 'connecting') {
                Update-TrayStatus -notifyIcon $script:NotifyIcon -status 'connecting'
                Write-Log "Status: Connecting to $($script:SSH_HOST):$($script:SSH_PORT)" "INFO"
                $script:LastConnectionState = 'connecting'
            }
            
            $script:TunnelProcess = Start-SSHTunnel
            
            if ($script:TunnelProcess) {
                # Log process details for debugging
                $processDetails = Get-ProcessDetails -process $script:TunnelProcess
                Write-Log "Started plink process: $processDetails" "INFO"
                Write-Host "  Started plink (PID: $($script:TunnelProcess.Id))" -ForegroundColor Gray
                
                # CRITICAL BUG FIX: Verify connection is actually active
                # Give plink time to establish the tunnel - check multiple times
                $connectionVerified = $false
                $maxAttempts = 5
                $attemptDelay = 1  # seconds between attempts
                
                for ($attempt = 1; $attempt -le $maxAttempts; $attempt++) {
                    Start-Sleep -Seconds $attemptDelay
                    
                    # Check BOTH: process running AND port is listening
                    $processRunning = !$script:TunnelProcess.HasExited
                    $portListening = Test-ConnectionActive -LocalPort $script:LOCAL_PORT
                    
                    Write-Log "Connection check #$attempt - Process: $processRunning, Port: $portListening" "INFO"
                    Write-Host "  [$attempt/$maxAttempts] Checking connection... Process: $processRunning, Port: $portListening" -ForegroundColor Gray
                    
                    if ($processRunning -and $portListening) {
                        $connectionVerified = $true
                        break
                    }
                    
                    # If process exited, stop checking
                    if (!$processRunning) {
                        break
                    }
                }
                
                if ($connectionVerified) {
                    # Connection VERIFIED - now safe to set GREEN icon
                    Write-Log "Status: Connection SUCCESS" "CONNECT"
                    Update-TrayStatus -notifyIcon $script:NotifyIcon -status 'connected'
                    $script:LastConnectionState = 'connected'
                    Write-Host "  [OK] SOCKS proxy established on port $LOCAL_PORT" -ForegroundColor Green
                }
                else {
                    # Connection failed verification - keep RED icon
                    # FIX: Kill the failed process immediately
                    if ($script:TunnelProcess -and !$script:TunnelProcess.HasExited) {
                        Write-Log "Status: Connection FAILED (port not listening after $maxAttempts attempts)" "ERROR"
                        Write-Host "  [ERROR] Port $LOCAL_PORT not listening. Current listeners:" -ForegroundColor Red
                        try {
                            Stop-Process -Id $script:TunnelProcess.Id -Force -ErrorAction SilentlyContinue
                            Start-Sleep -Milliseconds 200
                            $script:TunnelProcess.Dispose()
                        }
                        catch {}
                        netstat -ano 2>$null | Select-String "LISTENING" | Select-Object -First 10 | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkGray }
                    }
                    else {
                        Write-Log "Status: Connection FAILED (process exited)" "ERROR"
                        Write-Host "  [ERROR] Plink process exited unexpectedly" -ForegroundColor Red
                    }
                    # FIX: Always clear process reference
                    $script:TunnelProcess = $null
                    $script:LastConnectionState = 'failed'
                }
            }
            else {
                # Failed to start process - RED icon
                Update-TrayStatus -notifyIcon $script:NotifyIcon -status 'failed'
                $script:LastConnectionState = 'failed'
            }
        }
        
        # Monitor active connection
        if ($script:TunnelProcess -and !$script:TunnelProcess.HasExited) {
            # Connection is active - idle briefly to reduce CPU usage
            Start-Sleep -Milliseconds 500
        }
        else {
            # Connection lost - update state immediately
            if ($script:LastConnectionState -eq 'connected') {
                Write-Log "Status: Connection LOST" "DISCONNECT"
                Update-TrayStatus -notifyIcon $script:NotifyIcon -status 'disconnected'
                $script:LastConnectionState = 'disconnected'
            }
            
            # Show retrying status before delay
            if ($script:LastConnectionState -ne 'retrying') {
                Update-TrayStatus -notifyIcon $script:NotifyIcon -status 'retrying'
                Write-Log "Status: Retrying in $($RETRY_DELAY) seconds..." "WARN"
            }
            
            Write-Host "[$(Get-Date -Format 'HH:mm:ss')] Retrying in $($RETRY_DELAY) sec..." -ForegroundColor Yellow
            Start-Sleep -Seconds $script:RETRY_DELAY
            
            # Reset to connecting state for next attempt
            $script:LastConnectionState = 'connecting'
        }
    }
    catch {
        Write-Log "Unexpected error: $_" "ERROR"
        Update-TrayStatus -notifyIcon $script:NotifyIcon -status 'failed'
        $script:LastConnectionState = 'failed'
        Start-Sleep -Seconds $script:RETRY_DELAY
    }
}
