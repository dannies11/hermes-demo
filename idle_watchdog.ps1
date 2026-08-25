# ---------------------------------------------------------------
# Hermès idle watchdog – Windows PowerShell
#   • Sleep after 30 min of Hermès inactivity AND no user input for 5 min
#   • Shutdown after 90 min of Hermès inactivity AND no user input for 5 min
#   • Creating C:\Hermes\stay_awake disables both actions
# ---------------------------------------------------------------

# ----- 1️⃣ Helper: user idle time (seconds) -----
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Idle {
    [DllImport("user32.dll")]
    public static extern bool GetLastInputInfo(ref LASTINPUTINFO plii);
    public struct LASTINPUTINFO {
        public uint cbSize;
        public uint dwTime;
    }
    public static uint MillisecondsSinceLastInput() {
        LASTINPUTINFO lii = New LASTINPUTINFO();
        lii.cbSize = [System.Runtime.InteropServices.Marshal]::SizeOf(lii);
        if (!GetLastInputInfo(ref lii)) { return 0; }
        return (uint)Environment.TickCount - lii.dwTime;
    }
}
"@

function Get-UserIdleSeconds {
    [uint]$ms = [Idle]::MillisecondsSinceLastInput()
    return [math]::Floor($ms / 1000)
}

# ----- 2️⃣ Configurable thresholds -----
$hermesSleepThreshold   = 30   # minutes of Hermès inactivity before Sleep
$hermesShutdownThreshold = 90  # minutes of Hermès inactivity before Shutdown
$userIdleThresholdSec   = 300  # seconds of *no* user input required (5 min)

# ----- 3️⃣ Paths -------------------------------------------------
$stateFile = 'C:\Hermes\idle_state.txt'   # stores timestamp of first idle detection
$stayAwake = 'C:\Hermes\stay_awake'      # presence disables both actions

$now = Get-Date

# ----- 4️⃣ Stay‑awake flag -------------------------------------------------
if (Test-Path $stayAwake) {
    if (Test-Path $stateFile) { Remove-Item $stateFile -ErrorAction SilentlyContinue }
    exit 0
}

# ----- 5️⃣ Is the Hermès Docker container running? -------------------------
$containerRunning = (docker ps -f "name=hermes" --format "{{.ID}}" | Measure-Object).Count -gt 0

if ($containerRunning) {
    if (Test-Path $stateFile) { Remove-Item $stateFile -ErrorAction SilentlyCorrect }
    exit 0
}

# ----- 6️⃣ Hermès not running – record first idle timestamp -----
if (-not (Test-Path $stateFile)) {
    $now.ToString('o') | Out-File -FilePath $stateFile -Encoding utf8
    exit 0
}

# ----- 7️⃣ Compute elapsed idle time (Hermès) ------------------------------
$firstIdle = Get-Content $stateFile | ForEach-Object { [datetime]$_ }
$elapsed   = $now - $firstIdle   # System.TimeSpan

# ----- 8️⃣ Check user activity ------------------------------------------------
$userIdleSec = Get-UserIdleSeconds
if ($userIdleSec -lt $userIdleThresholdSec) {
    # User is still active → keep the PC awake.
    exit 0
}

# ----- 9️⃣ 30‑minute idle → Sleep (S3) ---------------------------------------
if ($elapsed.TotalMinutes -ge $hermesSleepThreshold -and $elapsed.TotalMinutes -lt $hermesShutdownThreshold) {
    rundll32.exe powrprof.dll,SetSuspendState 0,1,0
    exit 0
}

# ----- 1️⃣0️⃣ 90‑minute idle → Shutdown (S5) ----------------------------------
if ($elapsed.TotalMinutes -ge $hermesShutdownThreshold) {
    shutdown /s /t 0
    exit 0
}
