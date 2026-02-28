# SSH Tunnel Monitor - Functions
# Reusable functions for tray management, logging, SSH connectivity, and verification

# -----------------------------------------------------------------------------
# Initialize-Tray
# Creates and initializes the system tray icon with context menu
# Returns: NotifyIcon object
# -----------------------------------------------------------------------------
function Initialize-Tray {
    # Load required assemblies
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    
    # Create NotifyIcon
    $notifyIcon = New-Object System.Windows.Forms.NotifyIcon
    
    # Create context menu
    $contextMenu = New-Object System.Windows.Forms.ContextMenuStrip
    
    # Create Exit menu item
    $exitMenuItem = New-Object System.Windows.Forms.ToolStripMenuItem
    $exitMenuItem.Text = "Exit"
    $exitMenuItem.Add_Click({
        $script:Running = $false
    })
    
    # Add menu item to context menu
    $contextMenu.Items.Add($exitMenuItem) | Out-Null
    
    # Assign context menu to notify icon
    $notifyIcon.ContextMenuStrip = $contextMenu
    
    # Set default icon to RED (initial/disconnected state)
    if (Test-Path $script:ICON_DISCONNECTED) {
        $notifyIcon.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon($script:ICON_DISCONNECTED)
    }
    $notifyIcon.Text = "$($script:TRAY_TOOLTIP_PREFIX) - $($script:TRAY_TOOLTIP_INITIALIZING)"
    $notifyIcon.Visible = $true
    
    return $notifyIcon
}

# -----------------------------------------------------------------------------
# Update-TrayStatus
# Updates the tray icon color and tooltip based on connection status
# Parameters:
#   $notifyIcon - NotifyIcon object to update
#   $status     - 'connected', 'disconnected', 'connecting', 'retrying', 'failed'
# -----------------------------------------------------------------------------
function Update-TrayStatus {
    param (
        [Parameter(Mandatory = $true)]
        $notifyIcon,
        
        [Parameter(Mandatory = $true)]
        [ValidateSet('connected', 'disconnected', 'connecting', 'retrying', 'failed')]
        [string]$status
    )
    
    switch ($status) {
        'connected' {
            if (Test-Path $script:ICON_CONNECTED) {
                $notifyIcon.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon($script:ICON_CONNECTED)
            }
            $notifyIcon.Text = "$($script:TRAY_TOOLTIP_PREFIX) - $($script:TRAY_TOOLTIP_CONNECTED)"
        }
        'disconnected' {
            if (Test-Path $script:ICON_DISCONNECTED) {
                $notifyIcon.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon($script:ICON_DISCONNECTED)
            }
            $notifyIcon.Text = "$($script:TRAY_TOOLTIP_PREFIX) - $($script:TRAY_TOOLTIP_DISCONNECTED)"
        }
        'connecting' {
            if (Test-Path $script:ICON_DISCONNECTED) {
                $notifyIcon.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon($script:ICON_DISCONNECTED)
            }
            $notifyIcon.Text = "$($script:TRAY_TOOLTIP_PREFIX) - $($script:TRAY_TOOLTIP_CONNECTING)"
        }
        'retrying' {
            if (Test-Path $script:ICON_DISCONNECTED) {
                $notifyIcon.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon($script:ICON_DISCONNECTED)
            }
            $notifyIcon.Text = "$($script:TRAY_TOOLTIP_PREFIX) - $($script:TRAY_TOOLTIP_RETRYING)"
        }
        'failed' {
            if (Test-Path $script:ICON_DISCONNECTED) {
                $notifyIcon.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon($script:ICON_DISCONNECTED)
            }
            $notifyIcon.Text = "$($script:TRAY_TOOLTIP_PREFIX) - $($script:TRAY_TOOLTIP_FAILED)"
        }
    }
}

# -----------------------------------------------------------------------------
# Dispose-Tray
# Properly disposes the tray icon to prevent ghost icons
# Parameters:
#   $notifyIcon - NotifyIcon object to dispose
# -----------------------------------------------------------------------------
function Dispose-Tray {
    param (
        [Parameter(Mandatory = $true)]
        $notifyIcon
    )
    
    try {
        $notifyIcon.Visible = $false
        $notifyIcon.Dispose()
        [System.Windows.Forms.Application]::DoEvents()
    }
    catch {
        Write-Host "Error disposing tray icon: $_" -ForegroundColor Red
    }
}

# -----------------------------------------------------------------------------
# Write-Log
# Writes timestamped log entries to the log file
# Parameters:
#   $message - Log message (English)
#   $level   - 'INFO', 'ERROR', 'WARN', 'CONNECT', 'DISCONNECT'
# -----------------------------------------------------------------------------
function Write-Log {
    param (
        [Parameter(Mandatory = $true)]
        [string]$message,
        
        [Parameter(Mandatory = $false)]
        [ValidateSet('INFO', 'ERROR', 'WARN', 'CONNECT', 'DISCONNECT')]
        [string]$level = 'INFO'
    )
    
    # Create timestamp in required format
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    
    # Format log entry
    $logEntry = "[$timestamp] [$level] $message"
    
    # Append to log file with UTF8 encoding
    try {
        Add-Content -Path $script:LOG_FILE_PATH -Value $logEntry -Encoding UTF8
    }
    catch {
        Write-Host "Failed to write to log file: $_" -ForegroundColor Red
    }
}

# -----------------------------------------------------------------------------
# Test-PlinkAvailable
# Checks if plink.exe is accessible
# Returns: $true if found, $false otherwise
# -----------------------------------------------------------------------------
function Test-PlinkAvailable {
    try {
        $plinkPath = Get-Command $script:PLINK_PATH -ErrorAction Stop
        return $true
    }
    catch {
        return $false
    }
}

# -----------------------------------------------------------------------------
# Test-KeyFileExists
# Checks if the SSH key file exists
# Returns: $true if exists, $false otherwise
# -----------------------------------------------------------------------------
function Test-KeyFileExists {
    return Test-Path -Path $script:KEY_PATH
}

# -----------------------------------------------------------------------------
# Start-SSHTunnel
# Starts the SSH tunnel using plink (SOCKS proxy mode with -D)
# Returns: Process object if successful, $null on failure
# -----------------------------------------------------------------------------
function Start-SSHTunnel {
    # Build plink command with proper quoting for paths with spaces
    # -batch: disable interactive prompts (critical for non-interactive mode)
    # -N: no remote command (tunnel only)
    # -T: disable pseudo-terminal allocation
    
    # FIX: Do NOT redirect stdin/stdout/stderr - causes blocking when buffers fill
    # Use simple Start-Process instead
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $script:PLINK_PATH
    $psi.Arguments = "-ssh -N -T -batch -D $($script:LOCAL_PORT) $($script:SSH_USER)@$($script:SSH_HOST) -P $($script:SSH_PORT) -i `"$($script:KEY_PATH)`""
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    # FIX: No redirection - plink runs silently in background
    $psi.RedirectStandardInput = $false
    $psi.RedirectStandardOutput = $false
    $psi.RedirectStandardError = $false
    
    Write-Log "Starting SSH SOCKS proxy: $($script:SSH_USER)@$($script:SSH_HOST):$($script:SSH_PORT) -> localhost:$($script:LOCAL_PORT)" "CONNECT"
    
    try {
        $process = [System.Diagnostics.Process]::Start($psi)
        return $process
    }
    catch {
        Write-Log "Failed to start plink: $_" "ERROR"
        return $null
    }
}

# -----------------------------------------------------------------------------
# Stop-SshTunnel
# Gracefully stops the SSH tunnel process
# Parameters:
#   $process - Process object to stop
# -----------------------------------------------------------------------------
function Stop-SshTunnel {
    param (
        [Parameter(Mandatory = $false)]
        $process
    )
    
    if ($null -eq $process) {
        return
    }
    
    try {
        if (!$process.HasExited) {
            Write-Log "Stopping SSH tunnel process (PID: $($process.Id))" "DISCONNECT"
            Stop-Process -Id $process.Id -Force -ErrorAction Stop
            Start-Sleep -Milliseconds 300
        }
        $process.Dispose()
    }
    catch {
        Write-Log "Error stopping process: $_" "ERROR"
    }
}

# -----------------------------------------------------------------------------
# Test-ConnectionActive
# CRITICAL: Verifies if the SSH tunnel is actually working
# Checks if the local port is in LISTENING state
# Parameters:
#   $LocalPort - The local port to check
# Returns: $true if port is listening, $false otherwise
# -----------------------------------------------------------------------------
function Test-ConnectionActive {
    param (
        [Parameter(Mandatory = $true)]
        [string]$LocalPort
    )
    
    try {
        # Check if port is listening using netstat
        # Try multiple patterns to match different netstat output formats
        $netstat = netstat -ano 2>$null | Select-String "127\.0\.0\.1:$LocalPort\s+.*LISTENING"
        if ($null -ne $netstat) {
            return $true
        }
        
        # Fallback: check for any interface listening on this port
        $netstat = netstat -ano 2>$null | Select-String ":$LocalPort\s+.*LISTENING"
        return $null -ne $netstat
    }
    catch {
        Write-Log "Error checking connection status: $_" "ERROR"
        return $false
    }
}

# -----------------------------------------------------------------------------
# Test-TunnelActive
# Checks if the tunnel process is still running
# Parameters:
#   $process - Process object to check
# Returns: $true if running, $false otherwise
# -----------------------------------------------------------------------------
function Test-TunnelActive {
    param (
        [Parameter(Mandatory = $true)]
        $process
    )
    
    if ($null -eq $process) {
        return $false
    }
    
    try {
        return !$process.HasExited
    }
    catch {
        return $false
    }
}

# -----------------------------------------------------------------------------
# Get-ProcessDetails
# Gets detailed information about a process for debugging
# Parameters:
#   $process - Process object to inspect
# Returns: String with process details
# -----------------------------------------------------------------------------
function Get-ProcessDetails {
    param (
        [Parameter(Mandatory = $true)]
        $process
    )
    
    if ($null -eq $process) {
        return "Process: null"
    }
    
    try {
        $details = "Process: ID=$($process.Id), Name=$($process.ProcessName), Running=$(!$process.HasExited), ExitCode=$($process.ExitCode)"
        return $details
    }
    catch {
        return "Process: Error getting details - $_"
    }
}
