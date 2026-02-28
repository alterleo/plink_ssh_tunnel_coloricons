# SSH Tunnel Monitor v4.1 (SOCKS Proxy)

SSH tunnel manager for Windows with System Tray integration, automatic reconnection, and **SOCKS proxy support**.

## Requirements

- **Windows** (PowerShell 5.1 or 7+)
- **PuTTY/Plink**: `plink.exe` must be available in PATH
- **SSH Key**: `.ppk` file (PuTTY format)
- **.NET Framework**: System.Windows.Forms, System.Drawing (included in Windows)

## Installation

1. Ensure PuTTY is installed and `plink.exe` is available:
   ```powershell
   plink.exe -version
   ```

2. Configure connection settings in `config.ps1` (SOCKS proxy on port 1081):
   ```powershell
   $SSH_USER = ""
   $SSH_HOST = ""
   $SSH_PORT = ""
   $LOCAL_PORT = "1081"
   $KEY_PATH = "C:\Users\Uzver\.ssh\id_rsa.ppk"
   ```

3. Ensure the SSH key exists at the specified path.

4. Generate tray icons (run once):
   ```powershell
   .\assets\generate-icons.ps1
   ```

## Running

**Important:** The script requires STA (Single-Threaded Apartment) mode for System Tray support. If not started with `-STA`, it will auto-restart itself.

```powershell
# Recommended: Run in STA mode
powershell -STA -ExecutionPolicy Bypass -File ".\main.ps1"

# Or simply (will auto-restart in STA mode if needed)
.\main.ps1
```

## Project Structure

```
ssh-tunnel-monitor/
├── config.ps1              # Connection parameters
├── functions.ps1           # Functions (tray, logging, SSH, verification)
├── main.ps1                # Entry point with STA check
├── assets/
│   ├── icon_green.ico      # Connected status icon
│   ├── icon_red.ico        # Disconnected status icon
│   └── generate-icons.ps1  # Icon generator script
├── ssh_tunnel.log          # Log file (auto-generated)
└── README.md               # This file
```

## Features

- ✅ **System Tray Integration** - Resident icon in system tray
- ✅ **Verified Connection Status** - Checks port is actually listening
- ✅ **Bug-Fix Icon Logic** - Icon starts RED, turns GREEN only after verified connection
- ✅ **Auto-reconnect** on connection loss
- ✅ **Context Menu** - Right-click tray icon to exit
- ✅ **Logging** all events to `ssh_tunnel.log`
- ✅ **Graceful shutdown** via tray menu or Ctrl+C
- ✅ **Minimal CPU usage** in idle mode


## SOCKS Proxy Usage

Once connected (green icon), a SOCKS5 proxy is available on localhost:.

### Configure Browser/ Application

**Firefox/Chrome:**
- Proxy type: **SOCKS v5**
- Host: 127.0.0.1
- Port: 1081

## Tray Icon Status (v4.0 Bug Fix)

| Icon Color | Status | Tooltip | When |
|------------|--------|---------|------|
| 🔴 Red | Initializing | "SSH: Initializing..." | Script starting |
| 🔴 Red | Connecting | "SSH: Connecting..." | Attempting connection |
| 🟢 Green | Connected | "SSH: Connected" | **After verified connection** |
| 🔴 Red | Failed | "SSH: Connection Failed" | Connection failed |
| 🔴 Red | Disconnected | "SSH: Disconnected" | Connection lost |
| 🔴 Red | Retrying | "SSH: Retrying..." | Waiting before retry |


## Context Menu

Right-click the tray icon to access:

- **Exit** - Gracefully stops the tunnel and removes the tray icon

## Logs

Log file: `ssh_tunnel.log`

Entry format:
```
[YYYY-MM-DD HH:MM:SS] [LEVEL] Message
```

Levels: `INFO`, `ERROR`, `WARN`, `CONNECT`, `DISCONNECT`

Example log entries:
```
[2025-01-15 10:30:45] [INFO] Status: Initializing...
[2025-01-15 10:30:46] [INFO] Status: Connecting to 77.238.231.66:4567
[2025-01-15 10:30:48] [ERROR] Status: Connection FAILED (port not listening)
[2025-01-15 10:30:48] [WARN] Status: Retrying in 5 seconds...
[2025-01-15 10:30:53] [INFO] Status: Connecting to 77.238.231.66:4567
[2025-01-15 10:30:55] [CONNECT] Status: Connection SUCCESS
[2025-01-15 10:31:25] [DISCONNECT] Status: Connection LOST
```

## Troubleshooting

### plink.exe not found
Add PuTTY path to PATH or specify full path in `config.ps1`:
```powershell
$PLINK_PATH = "C:\Program Files\PuTTY\plink.exe"
```

### Key file not found
Check the key path in `config.ps1`. Key must be in **.ppk** format (PuTTY).

### Icons not showing
Run the icon generator script:
```powershell
.\assets\generate-icons.ps1
```

### Script crashes immediately
Ensure PowerShell is running in STA mode:
```powershell
powershell -STA -File .\main.ps1
```

### Icon stays red (never turns green)
Connection verification failed. Check:
1. SSH server is accessible
2. Key is valid and has correct permissions
3. No firewall blocking the connection
4. Test manually:
   ```powershell
   plink.exe -ssh root@77.238.231.66 -P 4567 -i "C:\Users\Uzver\.ssh\id_rsa.ppk" -N -D 1081
   ```

### Port already in use
If `$LOCAL_PORT` is already in use, the tunnel cannot establish. Check:
```powershell
netstat -ano | findstr ":1081"
```

## License

MIT

