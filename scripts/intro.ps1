# Naknut Service: boot menu, boot log, logo show, a real system check, then student-chosen setup
# (tools via winget, Git identity, optional GitHub sign-in). The ESP32-S3 types one line that runs this file.
# The check is read-only; the PC changes only after the student selects tools or enters a Git identity.
# Keep this file pure ASCII: non-ASCII glyphs are built from [char] codes so download encoding can't break them.
# PowerShell names are case-insensitive: never name a local $e, $w or $h (they would shadow $E, $w, $h).

# ================================ Setup ================================
$sw0 = [Diagnostics.Stopwatch]::StartNew()
$oe = [Console]::OutputEncoding
[Console]::OutputEncoding = [Text.Encoding]::UTF8   # the default OEM codepage prints most glyphs as '?'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$ui = $Host.UI.RawUI
$ui.BackgroundColor = 'Black'
Clear-Host
$ui.WindowTitle = 'Naknut Service'
$E = [char]27
$script:fast = $false
$vt = $Host.UI.SupportsVirtualTerminal
$w = $ui.WindowSize.Width
$h = $ui.WindowSize.Height

if ($vt -and ($w -lt 80 -or $h -lt 28)) {
  Write-Host "Window is $w x $h. Maximize it (Win+Up) for the full show, or press any key for text mode." -f DarkGray
  for ($i = 0; $i -lt 80; $i++) {
    Start-Sleep -m 100
    $w = $ui.WindowSize.Width; $h = $ui.WindowSize.Height
    if ($w -ge 80 -and $h -ge 28) { Start-Sleep -m 300; $w = $ui.WindowSize.Width; $h = $ui.WindowSize.Height; break }
    if ([Console]::KeyAvailable) { $null = [Console]::ReadKey($true); break }
  }
  Clear-Host
}
$plain = (-not $vt) -or $w -lt 80 -or $h -lt 28   # text mode: same checks as plain lines

# Row offsets from the logo top. Full layout needs 32 rows; compact fits 28-31 (a default 120x30 Windows Terminal).
$compact = $h -lt 32
$wordGap = $(if ($compact) {6} else {7})
$tagDy   = $(if ($compact) {12} else {14})
$ruleDy  = $(if ($compact) {14} else {16})
$pillDy  = $(if ($compact) {8} else {9})
try { [Console]::CursorVisible = $false } catch {}

# ================================ Constants ================================
# ANSI Shadow font: # = full block; = | a b c d = double-line box parts (the 3D shadow)
$FONT = @{
  N = '###b   ##b', '####b  ##|', '##a##b ##|', '##|c##b##|', '##| c####|', 'c=d  c===d'
  A = ' #####b ', '##a==##b', '#######|', '##a==##|', '##|  ##|', 'c=d  c=d'
  K = '##b  ##b', '##| ##ad', '#####ad ', '##a=##b ', '##|  ##b', 'c=d  c=d'
  U = '##b   ##b', '##|   ##|', '##|   ##|', '##|   ##|', 'c######ad', ' c=====d '
  T = '########b', 'c==##a==d', '   ##|   ', '   ##|   ', '   ##|   ', '   c=d   '
  S = '#######b', '##a====d', '#######b', 'c====##|', '#######|', 'c======d'
  E = '#######b', '##a====d', '#####b  ', '##a==d  ', '#######b', 'c======d'
  R = '######b ', '##a==##b', '######ad', '##a==##b', '##|  ##|', 'c=d  c=d'
  V = '##b   ##b', '##|   ##|', '##|   ##|', 'c##b ##ad', ' c####ad ', '  c===d  '
  I = '##b', '##|', '##|', '##|', '##|', 'c=d'
  C = ' ######b', '##a====d', '##|     ', '##|     ', 'c######b', ' c=====d'
}
$MAP = @{ '#' = [char]0x2588; '=' = [char]0x2550; '|' = [char]0x2551; 'a' = [char]0x2554; 'b' = [char]0x2557; 'c' = [char]0x255A; 'd' = [char]0x255D }

$CYAN = 34, 211, 238;  $VIOLET = 139, 92, 246;  $PINK = 236, 72, 153
$WHITE = 255, 255, 255; $SHADOW = 12, 10, 24
$INK = 226, 232, 240;  $MUTED = 148, 163, 184;  $DIM = 71, 85, 105;  $TRACK = 30, 41, 59
$GOOD = 34, 197, 94;   $WARN = 245, 158, 11;    $BAD = 239, 68, 68

$SPIN    = 0x280B, 0x2819, 0x2839, 0x2838, 0x283C, 0x2834, 0x2826, 0x2827, 0x2807, 0x280F | ForEach-Object { [char]$_ }
$EIGHTHS = 0x258F, 0x258E, 0x258D, 0x258C, 0x258B, 0x258A, 0x2589 | ForEach-Object { [char]$_ }
$CHECK = [char]0x2713; $CROSS = [char]0x2717; $DOT = [char]0x25CF; $DIAMOND = [char]0x25C6; $BLOCK = [char]0x2588
$HR = [string][char]0x2500

# ================================ Terminal primitives ================================
function Mix($a, $b, $t) { @([int]($a[0] + ($b[0] - $a[0]) * $t), [int]($a[1] + ($b[1] - $a[1]) * $t), [int]($a[2] + ($b[2] - $a[2]) * $t)) }
function Grad($t) {
  if ($t -lt 0) { $t = 0 }
  if ($t -gt 1) { $t = 1 }
  if ($t -lt .5) { Mix $CYAN $VIOLET ($t * 2) } else { Mix $VIOLET $PINK (($t - .5) * 2) }
}
function Fg($c) { "$E[38;2;$($c[0]);$($c[1]);$($c[2])m" }
function At($x, $y) { "$E[$($y + 1);$($x + 1)H" }
function Put($s) { [Console]::Write($s) }
function CenterX($len) { [math]::Max(0, [int](($w - $len) / 2)) }
function GradText($str, $y) {
  $n = [math]::Max(1, $str.Length - 1)
  $s = At (CenterX $str.Length) $y
  for ($i = 0; $i -lt $str.Length; $i++) { $s += (Fg (Grad ($i / $n))) + $str[$i] }
  $s
}
$TRACK_FG = Fg $TRACK

# ================================ Timing, sound, status bar ================================
$script:sec = -1
function Clock {
  if ($plain) { return }
  $now = Get-Date
  if ($now.Second -ne $script:sec) { $script:sec = $now.Second; Put ((At ($w - 10) 0) + (Fg $MUTED) + $now.ToString('HH:mm:ss')) }
}
# Animation delay; any key switches the rest of the show to no-delay, silent mode
function Wait($ms) {
  Clock
  if ($script:fast -or $plain) { return }
  if ([Console]::KeyAvailable) { $null = [Console]::ReadKey($true); $script:fast = $true; return }
  $end = [Environment]::TickCount + $ms
  while ($true) {
    $r = $end - [Environment]::TickCount
    if ($r -le 0) { break }
    Start-Sleep -m ([math]::Min($r, 30)); Clock
  }
}
function Nap($ms) { if (-not $script:fast) { Start-Sleep -m $ms } }   # menu delay: must not swallow keys
function Tone($f, $ms) { if ($script:fast -or $plain) { return }; try { [Console]::Beep([int]$f, $ms) } catch {} }   # Beep blocks: keep it short
function SoundStart { Tone 988 45; Tone 1319 60 }
function SoundEnd($ready) { if ($ready) { Tone 1319 60; Tone 1568 60; Tone 2093 140 } else { Tone 523 120; Tone 392 220 } }
function Phase($i, $name) {
  if ($plain) { return }
  Put ((At 1 ($h - 1)) + (' ' * 24) + (At 1 ($h - 1)) + (Fg $VIOLET) + "[0$i/08]" + (Fg $MUTED) + "  $name")
}
function Hint($msg) {
  if ($plain) { return }
  Put ((At ($w - 32) ($h - 1)) + (' ' * 30) + (At ($w - 2 - $msg.Length) ($h - 1)) + (Fg $DIM) + $msg)
}

# ================================ Logo ================================
function Glyphs($word) {
  $rows = @('', '', '', '', '', '')
  foreach ($ch in $word.ToCharArray()) { $f = $FONT["$ch"]; for ($r = 0; $r -lt 6; $r++) { $rows[$r] += $f[$r] } }
  $rows
}
function NewLogo($word, $y) {
  $g = Glyphs $word
  $letterOf = @(); $i = 0
  foreach ($ch in $word.ToCharArray()) { $letterOf += @($i) * $FONT["$ch"][0].Length; $i++ }
  @{ G = $g; W = $g[0].Length; X = [int](($w - $g[0].Length) / 2); Y = $y; LI = $letterOf }
}
# $glow: 0 = gradient color, 1 = pure white
function LogoCell($ch, $t, $glow) {
  if ($ch -eq ' ') { return ' ' }
  $c = Grad $t
  if ($ch -ne '#') { $c = Mix $c $SHADOW .6 }
  if ($glow -gt 0) { $c = Mix $c $WHITE $glow }
  (Fg $c) + $MAP["$ch"]
}
function LogoColumn($L, $x, $glow) {
  $s = ''; $t = $x / ($L.W - 1)
  for ($r = 0; $r -lt 6; $r++) { $s += (At ($L.X + $x) ($L.Y + $r)) + (LogoCell $L.G[$r][$x] $t $glow) }
  $s
}
function LogoText($L, $glow) { $s = ''; for ($x = 0; $x -lt $L.W; $x++) { $s += LogoColumn $L $x $glow }; $s }

function EnergyLine($y, $k) {
  $m = [int]($w / 2); $o = ''
  for ($x = 0; $x -lt $w - 1; $x++) { if ([math]::Abs($x - $m) -le $k) { $o += (At $x $y) + (Fg (Mix $TRACK (Grad ($x / $w)) .8)) + $HR } }
  $o
}
function PowerUp($y) { $m = [int]($w / 2); for ($k = 0; $k -le $m; $k += 4) { Put (EnergyLine $y $k); Wait 12 } }
function FadeLine($y) {
  foreach ($k in .5, .25, 0) {
    $o = ''
    for ($x = 0; $x -lt $w - 1; $x++) { $o += (At $x $y) + $(if ($k -gt 0) { (Fg (Mix $TRACK (Grad ($x / $w)) $k)) + $HR } else { ' ' }) }
    Put $o; Wait 40
  }
}
# Blocks land white-hot in random order and cool down; the shadow frame assembles after them.
# Letters start 3 frames apart and the second word 9 frames after the first, so they overlap.
function BuildLetters($Ls) {
  $byFrame = @{}; $max = 0; $rnd = New-Object Random
  for ($n = 0; $n -lt $Ls.Count; $n++) {
    $L = $Ls[$n]
    for ($r = 0; $r -lt 6; $r++) {
      for ($x = 0; $x -lt $L.W; $x++) {
        $ch = $L.G[$r][$x]
        if ($ch -eq ' ') { continue }
        $base = $n * 9 + $L.LI[$x] * 3
        $start = if ($ch -eq '#') { $base + $rnd.Next(8) } else { $base + 7 + $rnd.Next(5) }
        if ($start -gt $max) { $max = $start }
        $byFrame[$start] += , @($n, $x, $r)
      }
    }
  }
  for ($f = 0; $f -le $max + 4; $f++) {
    $o = ''
    for ($d = 0; $d -le 4; $d++) {
      if (-not $byFrame.ContainsKey($f - $d)) { continue }
      foreach ($cell in $byFrame[$f - $d]) {
        $L = $Ls[$cell[0]]
        $o += (At ($L.X + $cell[1]) ($L.Y + $cell[2])) + (LogoCell $L.G[$cell[2]][$cell[1]] ($cell[1] / ($L.W - 1)) (1 - $d / 4))
      }
    }
    Put $o; Wait 18
  }
}
# A few rows jump sideways with shifted hue for 4 frames, then snap back
function Glitch($Ls) {
  $rnd = New-Object Random
  for ($g = 0; $g -lt 4; $g++) {
    $o = ''
    foreach ($L in $Ls) {
      for ($r = 0; $r -lt 6; $r++) {
        $dx = 0; $hue = 0
        if ($rnd.Next(3) -eq 0) { $dx = $rnd.Next(-3, 4); $hue = .35 }
        $s = ''
        for ($x = 0; $x -lt $L.W; $x++) {
          $t = $x / ($L.W - 1)
          if ($hue -gt 0) { $t = ($t + $hue) % 1 }
          $s += LogoCell $L.G[$r][$x] $t 0
        }
        $o += (At 0 ($L.Y + $r)) + "$E[2K" + (At ($L.X + $dx) ($L.Y + $r)) + $s
      }
    }
    Put $o; Wait 45
  }
  $o = ''
  foreach ($L in $Ls) { for ($r = 0; $r -lt 6; $r++) { $o += (At 0 ($L.Y + $r)) + "$E[2K" }; $o += LogoText $L 0 }
  Put $o
}
function Shine($Ls) {
  $x0 = [math]::Min($Ls[0].X, $Ls[1].X)
  $x1 = [math]::Max($Ls[0].X + $Ls[0].W, $Ls[1].X + $Ls[1].W)
  for ($c = $x0 - 6; $c -lt $x1 + 6; $c += 2) {
    $o = ''
    foreach ($L in $Ls) {
      for ($q = $c - 6; $q -le $c + 5; $q++) {
        $lx = $q - $L.X
        if ($lx -ge 0 -and $lx -lt $L.W) { $o += LogoColumn $L $lx ([math]::Max(0, 1 - [math]::Abs($q - $c) / 5) * .85) }
      }
    }
    Put $o; Wait 10
  }
}
function Underline($y, $len) {
  $uw = $len + 6; $ux = CenterX $uw; $half = [int]($uw / 2)
  for ($k = 0; $k -le $half; $k += 2) {
    $o = ''
    foreach ($x in ($ux + $half - $k), ($ux + $half + $k)) { $o += (At $x $y) + (Fg (Mix $TRACK (Grad (($x - $ux) / $uw)) .7)) + $HR }
    Put $o; Wait 10
  }
}
# Logo, tagline and underline move up to the header position, two rows per frame
function SlideUp($Ls, $to, $tag) {
  while ($Ls[0].Y -gt $to) {
    $old = $Ls[0].Y; $ny = [math]::Max($to, $old - 2); $o = ''
    for ($y = $ny; $y -le $old + $tagDy + 1; $y++) { $o += (At 0 $y) + "$E[2K" }
    $Ls[0].Y = $ny; $Ls[1].Y = $ny + $wordGap
    $o += (LogoText $Ls[0] 0) + (LogoText $Ls[1] 0) + (GradText $tag ($ny + $tagDy))
    Put $o; Wait 20
  }
}
function SectionRule($title, $y) {
  $rule = $HR * (75 - $title.Length)
  Put ((At $rowX $y) + (Fg $INK) + $title + ' ')
  for ($i = 0; $i -lt $rule.Length; $i += 3) {
    $o = ''
    for ($j = $i; $j -lt [math]::Min($i + 3, $rule.Length); $j++) { $o += (At ($rowX + $title.Length + 1 + $j) $y) + (Fg (Mix $TRACK (Grad ($j / $rule.Length)) .5)) + $HR }
    Put $o; Wait 6
  }
}

# ================================ Check rows ================================
# Layout: icon(1) + 2 + label(11) + value(40, or 56 without a bar) + 2 + bar(14) + 1 + right text
$rowX = CenterX 76; $rowY = 0
$BAR_COLORS = @(0..13 | ForEach-Object { Fg (Grad ($_ / 13)) })
# Smooth bar at 1/8-cell resolution; each cell keeps its own gradient color
function Bar($frac, $n, $cols) {
  $tot = [int]($frac * $n * 8); $full = [math]::Floor($tot / 8); $part = $tot % 8; $s = ''
  for ($i = 0; $i -lt $n; $i++) {
    if ($i -lt $full) { $s += $cols[$i] + $BLOCK }
    elseif ($i -eq $full -and $part -gt 0) { $s += $cols[$i] + $EIGHTHS[$part - 1] }
    else { $s += $TRACK_FG + $HR }
  }
  $s
}
function Fit($s, $n) { if ($s.Length -gt $n) { $s.Substring(0, $n - 3) + '...' } else { $s.PadRight($n) } }
function StatusIcon($st) { if ($st -eq 'ok') { (Fg $GOOD) + $CHECK } elseif ($st -eq 'warn') { (Fg $WARN) + '!' } else { (Fg $BAD) + $CROSS } }
function Pending($i, $label) {
  if ($plain) { return }
  Put ((At $rowX ($rowY + $i)) + (Fg $CYAN) + $SPIN[$i] + '  ' + (Fg $MUTED) + $label.PadRight(11) + (Fg $DIM) + 'probing...')
  Wait 120
}
# Slides in from the right while fading up, the bar charges (percent counts up), the icon flashes white and lands
function Row($i, $st, $label, $val, $frac, $right) {
  if ($plain) {
    $tag = '[FAIL]'; $color = 'Red'
    if ($st -eq 'ok') { $tag = '[ OK ]'; $color = 'Green' } elseif ($st -eq 'warn') { $tag = '[WARN]'; $color = 'Yellow' }
    Write-Host ('  {0}  {1}{2}  {3}' -f $tag, $label.PadRight(11), $val, $right) -f $color
    return
  }
  $y = $rowY + $i
  $v = Fit $val $(if ($null -eq $frac) {56} else {40})
  $pct = $null; if ($right -match '^\s*(\d+)%$') { $pct = [double]$Matches[1] }
  $slide = [math]::Max(0, [math]::Min(16, $w - 1 - ($rowX + 14 + $v.Length)))   # never wraps past the window edge
  for ($k = 4; $k -ge 0; $k--) {
    Put ((At 0 $y) + "$E[2K" + (At ($rowX + [int]($k * $slide / 4)) $y) + (Fg $CYAN) + $SPIN[$k] + '  ' + (Fg (Mix $MUTED $DIM ($k / 4))) + $label.PadRight(11) + (Fg (Mix $INK $DIM ($k / 4))) + $v)
    Wait 14
  }
  if ($null -ne $frac) {
    for ($k = 1; $k -le 8; $k++) {
      $rt = $(if ($null -ne $pct) { '{0,3:0}%' -f ($pct * $k / 8) } else { $right })
      Put ((At ($rowX + 56) $y) + (Bar ($frac * $k / 8) 14 $BAR_COLORS) + ' ' + (Fg $MUTED) + $rt)
      Wait 12
    }
  }
  Put ((At $rowX $y) + (Fg $WHITE) + $(if ($st -eq 'ok') { $CHECK } elseif ($st -eq 'warn') { '!' } else { $CROSS })); Wait 35
  Put ((At $rowX $y) + (StatusIcon $st)); Wait 50
}
function LiveRow($i, $val, $frac) { Put ((At ($rowX + 14) ($rowY + $i)) + (Fg $INK) + (Fit $val 40) + '  ' + (Bar $frac 14 $BAR_COLORS)) }

# ================================ Measurements ================================
# Best of 3 TCP connects to :443 (ICMP is often blocked); DNS is resolved first so it isn't counted
function Latency($hostName) {
  try {
    $ip = [Net.Dns]::GetHostAddresses($hostName) | Where-Object { $_.AddressFamily -eq 'InterNetwork' } | Select-Object -First 1
    if (-not $ip) { return $null }
    $best = $null
    for ($k = 0; $k -lt 3; $k++) {
      $c = New-Object Net.Sockets.TcpClient
      $sw = [Diagnostics.Stopwatch]::StartNew()
      $ar = $c.BeginConnect($ip, 443, $null, $null)
      if ($ar.AsyncWaitHandle.WaitOne(3000)) {
        $c.EndConnect($ar); $ms = $sw.ElapsedMilliseconds
        if ($null -eq $best -or $ms -lt $best) { $best = $ms }
      }
      $c.Close()
    }
    $best
  } catch { $null }
}
function Gauge($mbps) { if ($mbps -le 1) { 0 } else { [math]::Min(1, [math]::Log10($mbps) / 3) } }   # log scale: 1 Mbps empty, 1000 full
# Downloads for at most 1.5 s / 25 MB from Cloudflare's speed endpoint, redrawing the gauge as bytes arrive
function SpeedTest($i) {
  $req = $null; $mbps = $null
  try {
    $req = [Net.HttpWebRequest]::Create('https://speed.cloudflare.com/__down?bytes=25000000')
    $req.Timeout = 5000; $req.ReadWriteTimeout = 5000
    $stream = $req.GetResponse().GetResponseStream()
    $buf = New-Object byte[] 65536; $tot = 0; $last = 0
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt 1500) {
      $n = $stream.Read($buf, 0, $buf.Length)
      if ($n -le 0) { break }
      $tot += $n
      if (-not $plain -and $sw.ElapsedMilliseconds - $last -ge 120) {
        $last = $sw.ElapsedMilliseconds
        $now = $tot * 8 / 1e6 / $sw.Elapsed.TotalSeconds
        LiveRow $i ('{0:0.0} Mbps   measuring...' -f $now) (Gauge $now); Clock
      }
    }
    if ($sw.Elapsed.TotalSeconds -gt 0) { $mbps = $tot * 8 / 1e6 / $sw.Elapsed.TotalSeconds }
  } catch { $mbps = $null }
  finally { if ($req) { $req.Abort() } }
  $mbps
}

# ================================ Setup: choose tools, identity, install, sign-in ================================
# Label is the short name used in result rows (11 columns)
$SILENT = '--silent --disable-interactivity'
$TOOLS = @(
  @{ Name = 'Git';                Label = 'Git';        Id = 'Git.Git';                       Cmd = 'git';       Reg = '^Git( version|$)';               Args = $SILENT; Desc = 'version control, needed for class' }
  @{ Name = 'Visual Studio Code'; Label = 'VS Code';    Id = 'Microsoft.VisualStudioCode';    Cmd = 'code';      Reg = '^Microsoft Visual Studio Code'; Args = $SILENT; Desc = 'code editor' }
  @{ Name = 'Python 3.13';        Label = 'Python';     Id = 'Python.Python.3.13';            Cmd = 'python';    Reg = '^Python 3\.13\.';             Args = $SILENT; Desc = 'Python language + pip' }
  @{ Name = 'GitHub CLI';         Label = 'GitHub CLI'; Id = 'GitHub.cli';                    Cmd = 'gh';        Reg = '^GitHub CLI';                   Args = $SILENT; Desc = 'GitHub from the terminal' }
  @{ Name = 'Node.js LTS';        Label = 'Node.js';    Id = 'OpenJS.NodeJS.LTS';             Cmd = 'node';      Reg = '^Node\.js';                     Args = $SILENT; Desc = 'JavaScript runtime + npm' }
  @{ Name = 'Docker Desktop';     Label = 'Docker';     Id = 'Docker.DockerDesktop';          Cmd = 'docker';    Reg = '^Docker Desktop';               Args = $SILENT; Desc = 'containers (WSL 2, needs a restart)' }
  # Npcap (live capture) ships only inside the .exe setup and its license forbids a silent install, so the student clicks through it
  @{ Name = 'Wireshark';          Label = 'Wireshark';  Id = 'WiresharkFoundation.Wireshark'; Cmd = 'wireshark'; Reg = '^Wireshark';                    Args = '--interactive --installer-type nullsoft'; Desc = 'packet analyzer (setup window opens)' }
)
$RESET = "$E[0m"; $ROW_BG = "$E[48;2;30;41;59m"; $SQUARE = [char]0x25A0
$script:lastInstall = ''

function HasCommand($name) {
  $c = Get-Command $name -ErrorAction SilentlyContinue | Select-Object -First 1
  [bool]($c -and $c.Source -notlike '*\WindowsApps\*')   # the Microsoft Store 'python' stub is not Python
}
$script:programs = $null
function InstalledPrograms {
  if ($null -eq $script:programs) {
    $keys = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $script:programs = @(Get-ItemProperty $keys -ErrorAction SilentlyContinue | ForEach-Object { $_.DisplayName } | Where-Object { $_ })
  }
  $script:programs
}
function IsInstalled($tool) { (HasCommand $tool.Cmd) -or [bool](@(InstalledPrograms) -match $tool.Reg) }
function RefreshPath { $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') }
function ClearArea($y0) { if ($plain) { return }; $o = ''; for ($y = $y0; $y -le $h - 2; $y++) { $o += (At 0 $y) + "$E[2K" }; Put $o }
function Section($title, $y) { if ($plain) { Write-Host; Write-Host $title -f White } else { ClearArea $y; SectionRule $title $y } }
# Pill stamps open from its center
function Pill($y, $text, $bg) {
  if ($plain) { return }
  $pl = $text.Length; $px = CenterX $pl
  for ($k = 2; $k -le $pl + 1; $k += 2) {
    $a = [math]::Max(0, [int](($pl - $k) / 2))
    Put ((At ($px + $a) $y) + "$E[48;2;${bg}m$E[38;2;255;255;255m" + $text.Substring($a, [math]::Min($k, $pl - $a)) + $RESET); Nap 18
  }
}
function KeysHint($y, $pairs) {
  $len = 0; $s = ''
  for ($i = 0; $i -lt $pairs.Count; $i += 2) { $len += $pairs[$i].Length + $pairs[$i + 1].Length + 5; $s += (Fg $INK) + $pairs[$i] + ' ' + (Fg $DIM) + $pairs[$i + 1] + '    ' }
  Put ((At 0 $y) + "$E[2K" + (At (CenterX ($len - 4)) $y) + $s)
}
function NextKey { while (-not [Console]::KeyAvailable) { Start-Sleep -m 40; Clock }; [Console]::ReadKey($true) }

function ToolRow($i, $y, $isCur, $isDone, $isPick, $flash) {
  $t = $TOOLS[$i]
  if ($isDone) { $box = (Fg $GOOD) + "[$CHECK]"; $state = 'installed'; $sc = $GOOD }
  elseif ($isPick) { $box = (Fg $(if ($flash) { $WHITE } else { $CYAN })) + "[$SQUARE]"; $state = 'will install'; $sc = $CYAN }
  else { $box = (Fg $DIM) + '[ ]'; $state = ''; $sc = $DIM }
  $bg = $(if ($isCur) { $ROW_BG } else { '' })
  $mark = $(if ($isCur) { (Fg $CYAN) + [char]0x203A } else { ' ' })
  Put ((At 0 $y) + "$E[2K" + (At ($rowX - 2) $y) + $bg + $mark + ' ' + $box + '  ' + (Fg $(if ($isCur) { $INK } else { $MUTED })) + $t.Name.PadRight(20) + (Fg $DIM) + $t.Desc.PadRight(36) + (Fg $sc) + $state.PadRight(13) + $RESET)
}
# Checklist after READY. Installed tools are shown as done and locked; Git is pre-selected.
function ChooseTools($y0) {
  $n = $TOOLS.Count
  $done = @($TOOLS | ForEach-Object { IsInstalled $_ })
  $pick = @(for ($i = 0; $i -lt $n; $i++) { (-not $done[$i]) -and $TOOLS[$i].Id -eq 'Git.Git' })
  if ($plain) {
    for ($i = 0; $i -lt $n; $i++) {
      if ($done[$i]) { Write-Host ('  [installed] ' + $TOOLS[$i].Name) -f Green; continue }
      $answer = Read-Host ('  Install ' + $TOOLS[$i].Name + '? [' + $(if ($pick[$i]) { 'Y/n' } else { 'y/N' }) + ']')
      if ($answer) { $pick[$i] = $answer -match '^[yY]' }
    }
  } else {
    $cur = 0
    for ($i = 0; $i -lt $n; $i++) { ToolRow $i ($y0 + $i) ($i -eq $cur) $done[$i] $pick[$i] $false; Nap 45 }
    KeysHint ($y0 + $n + 1) @("$([char]0x2191)$([char]0x2193)", 'move', 'Space', 'select', 'Enter', 'continue', 'Esc', 'skip')
    while ($true) {
      $key = (NextKey).Key; $prev = $cur
      if ($key -eq 'UpArrow') { $cur = ($cur - 1 + $n) % $n }
      elseif ($key -eq 'DownArrow') { $cur = ($cur + 1) % $n }
      elseif ($key -eq 'Spacebar' -and -not $done[$cur]) {
        $pick[$cur] = -not $pick[$cur]
        if ($pick[$cur]) { ToolRow $cur ($y0 + $cur) $true $false $true $true; Start-Sleep -m 90 }
      }
      elseif ($key -eq 'Enter') { break }
      elseif ($key -eq 'Escape') { for ($i = 0; $i -lt $n; $i++) { $pick[$i] = $false }; break }
      ToolRow $prev ($y0 + $prev) $false $done[$prev] $pick[$prev] $false
      ToolRow $cur ($y0 + $cur) $true $done[$cur] $pick[$cur] $false
    }
    ToolRow $cur ($y0 + $cur) $false $done[$cur] $pick[$cur] $false
  }
  for ($i = 0; $i -lt $n; $i++) { if ($pick[$i]) { $TOOLS[$i] } }   # caller wraps in @()
}

function IsValid($kind, $v) { if ($kind -eq 'email') { $v -match '^[^@\s]+@[^@\s]+\.[^@\s]+$' } else { $v.Trim().Length -ge 2 } }
# Rounded 3-row box; $color $null = gradient border (focused)
function BoxText($x, $y, $bw, $label, $color) {
  $rows = ([char]0x256D + ($HR * ($bw - 2)) + [char]0x256E), ([string][char]0x2502 + (' ' * ($bw - 2)) + [char]0x2502), ([char]0x2570 + ($HR * ($bw - 2)) + [char]0x256F)
  $s = ''
  for ($r = 0; $r -lt 3; $r++) {
    $s += At $x ($y + $r)
    for ($i = 0; $i -lt $bw; $i++) { $s += $(if ($color) { $color } else { Fg (Grad ($i / ($bw - 1))) }) + $rows[$r][$i] }
  }
  if ($label) { $s += (At ($x + 2) $y) + (Fg $INK) + " $label " }
  $s
}
# Text field: box opens from the center, border glows while focused, cursor blinks, error shows under the field.
# Returns the trimmed value, or $null when skipped with Esc (or left empty in text mode).
function InputBox($y, $label, $hint, $err, $value, $kind) {
  $v = [string]$value
  if ($plain) {
    while ($true) {
      $answer = Read-Host ("  $label" + $(if ($v) { " [$v]" } else { '' }))
      if (-not $answer) { $answer = $v }
      if (-not $answer) { return $null }
      if (IsValid $kind $answer) { return $answer.Trim() }
      Write-Host "  $err" -f Yellow
    }
  }
  $bw = 56; $bx = CenterX $bw; $inner = $bw - 4
  for ($k = 4; $k -lt $bw; $k += 6) { Put (BoxText ($bx + [int](($bw - $k) / 2)) $y $k '' (Fg $DIM)); Nap 12 }
  $state = 'edit'; $msg = $hint; $redraw = $true; $cursorOn = $true; $tick = [Environment]::TickCount
  while ($true) {
    if ($redraw) {
      $border = $(if ($state -eq 'err') { Fg $BAD } elseif ($state -eq 'ok') { Fg $GOOD } else { $null })
      Put ((BoxText $bx $y $bw $label $border) + (At 0 ($y + 3)) + "$E[2K" + (At ($bx + 2) ($y + 3)) + (Fg $(if ($state -eq 'err') { $BAD } else { $DIM })) + $msg)
      $redraw = $false
    }
    $shown = $(if ($v.Length -gt $inner - 2) { $v.Substring($v.Length - ($inner - 2)) } else { $v })
    $caret = $(if ($cursorOn) { (Fg $CYAN) + $BLOCK } else { ' ' })
    Put ((At ($bx + 2) ($y + 1)) + (Fg $INK) + $shown + $caret + (' ' * [math]::Max(0, $inner - 1 - $shown.Length)))
    if ($state -eq 'ok') { break }
    if (-not [Console]::KeyAvailable) {
      Start-Sleep -m 40; Clock
      if ([Environment]::TickCount - $tick -ge 500) { $tick = [Environment]::TickCount; $cursorOn = -not $cursorOn }
      continue
    }
    $key = [Console]::ReadKey($true); $cursorOn = $true; $tick = [Environment]::TickCount
    if ($key.Key -eq 'Enter') {
      if (IsValid $kind $v) { $state = 'ok'; $msg = ''; $cursorOn = $false } else { $state = 'err'; $msg = $err }
      $redraw = $true; continue
    }
    if ($key.Key -eq 'Escape') { Put ((BoxText $bx $y $bw $label (Fg $DIM)) + (At ($bx + 2) ($y + 3)) + (Fg $DIM) + 'skipped'.PadRight($inner)); return $null }
    if ($key.Key -eq 'Backspace') { if ($v.Length) { $v = $v.Substring(0, $v.Length - 1) } }
    elseif ([int]$key.KeyChar -ge 32 -and $v.Length -lt 60) { $v += $key.KeyChar }
    if ($state -eq 'err') { $state = 'edit'; $msg = $hint; $redraw = $true }
  }
  Put ((At ($bx + $bw - 3) ($y + 1)) + (Fg $GOOD) + $CHECK); Nap 250
  $v.Trim()
}

# Two pill buttons; arrows/Tab switch, Y/N answer directly, Enter confirms, Esc = No
function AskYesNo($y, $question) {
  if ($plain) { $answer = Read-Host "  $question [Y/n]"; return (-not $answer -or $answer -match '^[yY]') }
  Put (GradText $question $y)
  $yes = $true; $confirmed = $false; $bx = CenterX 20
  KeysHint ($y + 4) @("$([char]0x2190)$([char]0x2192)", 'choose', 'Enter', 'confirm')
  while ($true) {
    $on = "$E[48;2;139;92;246m$E[38;2;255;255;255m"; $off = $ROW_BG + (Fg $MUTED)
    Put ((At $bx ($y + 2)) + $(if ($yes) { $on } else { $off }) + '   Yes   ' + $RESET + '   ' + $(if ($yes) { $off } else { $on }) + '   No   ' + $RESET)
    if ($confirmed) { break }
    $key = (NextKey).Key
    if ($key -eq 'LeftArrow' -or $key -eq 'RightArrow' -or $key -eq 'Tab') { $yes = -not $yes }
    elseif ($key -eq 'Y') { $yes = $true; $confirmed = $true }
    elseif ($key -eq 'N' -or $key -eq 'Escape') { $yes = $false; $confirmed = $true }
    elseif ($key -eq 'Enter') { $confirmed = $true }
  }
  Nap 150
  $yes
}

function ReadShared($path) {
  try { $fs = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite'); $sr = New-Object IO.StreamReader($fs); $text = $sr.ReadToEnd(); $sr.Close(); $text } catch { '' }
}
function Elapsed($ts) { '{0}:{1:00}' -f [math]::Floor($ts.TotalMinutes), $ts.Seconds }
function ToBytes($num, $unit) { [double]$num * @{ KB = 1KB; MB = 1MB; GB = 1GB }[$unit] }
# winget runs hidden with its output in a log; the log becomes the live status (resolving / downloading x% / installing)
function InstallTool($i, $tool) {
  $y = $rowY + $i
  $k = 0
  while (Get-Process winget -ErrorAction SilentlyContinue) {
    if ($plain) { if ($k -eq 0) { Write-Host '  Waiting for another install to finish...' -f Yellow } }
    else { Put ((At $rowX $y) + (Fg $WARN) + $SPIN[$k % 10] + '  ' + (Fg $INK) + $tool.Label.PadRight(11) + (Fg $MUTED) + 'waiting for another install to finish...') }
    $k++; Start-Sleep -m 200; Clock
  }
  $script:programs = $null; RefreshPath
  if (IsInstalled $tool) {
    $script:lastInstall = 'already installed'
    Row $i 'ok' $tool.Label $script:lastInstall
    return $true
  }
  $log = Join-Path $env:TEMP ('naknut-' + $tool.Id + '.log')
  $psi = New-Object Diagnostics.ProcessStartInfo 'cmd.exe', ('/c winget install --id ' + $tool.Id + ' -e --source winget ' + $tool.Args + ' --accept-package-agreements --accept-source-agreements > "' + $log + '" 2>&1')
  $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
  $proc = [Diagnostics.Process]::Start($psi)
  $sw = [Diagnostics.Stopwatch]::StartNew(); $k = 0
  if ($plain) { Write-Host ('  Installing ' + $tool.Name + ' ...') -f Cyan }
  while (-not $proc.HasExited) {
    if (-not $plain) {
      $text = ReadShared $log; $frac = $null; $status = 'resolving...'
      if ($text -match 'Starting package install') { $status = $(if ($tool.Args -match 'interactive') { 'follow the setup window' } else { 'installing...' }) }
      elseif ($text -match 'Downloading') {
        $status = 'downloading...'
        $m = [regex]::Matches($text, '([\d.]+)\s*(KB|MB|GB)\s*/\s*([\d.]+)\s*(KB|MB|GB)')
        if ($m.Count) {
          $g = $m[$m.Count - 1].Groups
          $frac = [math]::Min(1, (ToBytes $g[1].Value $g[2].Value) / [math]::Max(1, (ToBytes $g[3].Value $g[4].Value)))
          $status = 'downloading {0,3:0}%' -f ($frac * 100)
        }
      }
      $bar = $(if ($null -ne $frac) { Bar $frac 14 $BAR_COLORS } else { ' ' * 14 })
      Put ((At $rowX $y) + (Fg $CYAN) + $SPIN[$k % 10] + '  ' + (Fg $INK) + $tool.Label.PadRight(11) + (Fg $MUTED) + $status.PadRight(18) + $bar + '  ' + (Fg $DIM) + (Elapsed $sw.Elapsed))
      $k++
    }
    Start-Sleep -m 120; Clock
  }
  $code = $proc.ExitCode
  $ok = $code -eq 0 -or $code -eq -1978335189 -or $code -eq -1978335135   # 0x8A15002B no upgrade, 0x8A150061 already installed
  $script:programs = $null
  $script:lastInstall = $(if ($code -eq 0) { 'installed' } elseif ($ok) { 'already installed' } else { 'failed (exit 0x{0:X8}), log in %TEMP%' -f $code }) + '  ' + (Elapsed $sw.Elapsed)
  Row $i $(if ($ok) { 'ok' } else { 'fail' }) $tool.Label $script:lastInstall
  $ok
}
function Worst($a, $b) { $rank = @{ ok = 0; warn = 1; fail = 2 }; if ($rank[$b] -gt $rank[$a]) { $b } else { $a } }
# Replace a tool's summary row with its configuration result (keeps the summary short enough for a 28-row window)
function MergeSummary($label, $st, $text) {
  for ($j = 0; $j -lt $script:summary.Count; $j++) {
    if ($script:summary[$j][1] -eq $label) { $script:summary[$j] = @((Worst $script:summary[$j][0] $st), $label, $text); return }
  }
  $script:summary += , @($st, $label, $text)
}
function WslReady { try { $null = & wsl.exe --status 2>&1; $LASTEXITCODE -eq 0 } catch { $false } }
function InDockerGroup {
  $members = & net.exe localgroup docker-users 2>$null
  [bool]($members | Where-Object { $_.Trim() -eq $env:USERNAME -or $_.Trim() -like "*\$env:USERNAME" })
}
# Docker needs virtualization, WSL 2 and the student in docker-users. Checks are read-only; each fix asks for UAC; nothing restarts on its own.
function ConfigureDocker($i) {
  $restart = $false
  Pending $i 'VT-x/AMD-V'
  $virt = (Get-CimInstance Win32_ComputerSystem).HypervisorPresent -or (Get-CimInstance Win32_Processor | Select-Object -First 1).VirtualizationFirmwareEnabled
  Row $i $(if ($virt) { 'ok' } else { 'warn' }) 'VT-x/AMD-V' $(if ($virt) { 'enabled' } else { 'off - turn on virtualization in BIOS/UEFI' })

  Pending ($i + 1) 'WSL 2'
  $wsl = WslReady
  if (-not $wsl) {
    if (-not $plain) { Put ((At ($rowX + 14) ($rowY + $i + 1)) + (Fg $WARN) + 'installing - approve the Windows prompt'.PadRight(56)) }
    try { $p = Start-Process wsl.exe -ArgumentList '--install', '--no-distribution' -Verb RunAs -Wait -PassThru; $wsl = $p.ExitCode -eq 0; $restart = $wsl } catch { $wsl = $false }
  }
  Row ($i + 1) $(if ($wsl) { 'ok' } else { 'fail' }) 'WSL 2' $(if ($restart) { 'installed - restart needed' } elseif ($wsl) { 'ready' } else { 'not installed - prompt declined or failed' })

  Pending ($i + 2) 'Docker user'
  $member = InDockerGroup; $added = $false
  if (-not $member) {
    try { $null = Start-Process net.exe -ArgumentList 'localgroup', 'docker-users', "$env:USERDOMAIN\$env:USERNAME", '/add' -Verb RunAs -Wait -PassThru -WindowStyle Hidden } catch {}
    $member = InDockerGroup; $added = $member; if ($added) { $restart = $true }
  }
  Row ($i + 2) $(if ($member) { 'ok' } else { 'fail' }) 'Docker user' $(if ($added) { "$env:USERNAME added to docker-users - sign out to apply" } elseif ($member) { "$env:USERNAME is in docker-users" } else { 'not in docker-users - prompt declined or failed' })

  $st = $(if (-not $wsl -or -not $member) { 'fail' } elseif (-not $virt) { 'warn' } else { 'ok' })
  @{ St = $st; Restart = $restart }
}
# Live capture needs the Npcap driver; tshark -D lists the interfaces it can really capture on
function ConfigureWireshark($i) {
  Pending $i 'Npcap'
  $npcap = [bool](Get-Service npcap -ErrorAction SilentlyContinue)
  Row $i $(if ($npcap) { 'ok' } else { 'fail' }) 'Npcap' $(if ($npcap) { 'capture driver installed' } else { 'missing - reinstall Wireshark and keep Install Npcap ticked' })
  Pending ($i + 1) 'Capture'
  $tshark = Join-Path $env:ProgramFiles 'Wireshark\tshark.exe'; $n = 0
  if ($npcap -and (Test-Path $tshark)) { $n = @(& $tshark -D 2>$null | Where-Object { $_ -match 'NPF_' }).Count }
  Row ($i + 1) $(if ($n) { 'ok' } else { 'fail' }) 'Capture' $(if ($n) { "$n interfaces ready" } else { 'no capture interfaces' })
  @{ St = $(if ($n) { 'ok' } else { 'fail' }); Restart = $false }
}
# Hands the console to the sign-in flow (browser + one-time code); gh when installed, else Git Credential Manager
function SignIn {
  if (-not $plain) { Put ($RESET + (At 0 ($rowY + 5))) }
  try { [Console]::CursorVisible = $true } catch {}
  # Start-Process keeps the real console (a captured call would hide the one-time code and break the prompts)
  if (HasCommand 'gh') { $p = Start-Process gh -ArgumentList 'auth', 'login', '--hostname', 'github.com', '--git-protocol', 'https', '--web' -NoNewWindow -Wait -PassThru }
  else { $p = Start-Process git -ArgumentList 'credential-manager', 'github', 'login' -NoNewWindow -Wait -PassThru }
  $ok = $p.ExitCode -eq 0
  try { [Console]::CursorVisible = $false } catch {}
  $ok
}
# Repaint the header after something else (the sign-in flow) printed to the console
function RedrawHeader {
  if ($plain) { return }
  Put ("$E[2J" + (At 1 0) + (Fg $CYAN) + $DIAMOND + (Fg $INK) + ' NAKNUT SERVICE' + (LogoText $L1 0) + (LogoText $L2 0) + (GradText $tagline ($top + $tagDy)))
  $script:sec = -1
}

# ================================ Boot menu + boot log ================================
# GRUB-style; every entry is real; the default boots after 3 s without input
$script:entry = 'Naknut Service - System Check'
function BootMenu {
  $items = 'Naknut Service - System Check', 'Naknut Service - System Check (no animation)', 'Exit to PowerShell'
  $sel = 0; $auto = $true; $ticks = 30; $redraw = $true; $go = $false
  $gray = Fg @(170, 170, 170); $inverse = "$E[48;2;220;220;220m$E[38;2;0;0;0m"
  $bx = 2; $bw = $w - 4; $by = 3; $bh = $h - 11; $fy = $by + $bh + 2

  Put "$E[2J"
  $title = 'NAKNUT BOOT  version 1.0'; $tx = CenterX $title.Length
  for ($i = 1; $i -le $title.Length; $i++) { Put ((At $tx 1) + $gray + $title.Substring(0, $i)); Nap 12 }
  # Box draws itself: top and bottom race in opposite directions, then the sides drop
  $boxTop = [char]0x250C + ($HR * ($bw - 2)) + [char]0x2510
  $bottom = [char]0x2514 + ($HR * ($bw - 2)) + [char]0x2518
  for ($i = 0; $i -lt $bw; $i += 6) {
    $n = [math]::Min(6, $bw - $i)
    Put ((At ($bx + $i) $by) + $gray + $boxTop.Substring($i, $n) + (At ($bx + $bw - $i - $n) ($by + $bh)) + $bottom.Substring($bw - $i - $n, $n)); Nap 6
  }
  for ($y = $by + 1; $y -lt $by + $bh; $y++) { Put ((At $bx $y) + $gray + [char]0x2502 + (At ($bx + $bw - 1) ($by + $bh - ($y - $by))) + [char]0x2502); Nap 8 }
  $help = "Use the $([char]0x2191) and $([char]0x2193) keys to select which entry is highlighted.", 'Press enter to boot the selected entry, or q to exit.'
  for ($l = 0; $l -lt 2; $l++) {
    for ($i = 4; $i -le $help[$l].Length + 3; $i += 4) { Put ((At ($bx + 3) ($fy + $l)) + $gray + $help[$l].Substring(0, [math]::Min($i, $help[$l].Length))); Nap 6 }
  }

  while ($true) {
    if ($redraw) {
      $o = ''
      for ($i = 0; $i -lt $items.Count; $i++) {
        $line = ($(if ($i -eq $sel) { '*' } else { ' ' }) + $items[$i]).PadRight($bw - 4)
        $o += (At ($bx + 2) ($by + 1 + $i)) + $(if ($i -eq $sel) { $inverse + $line + "$E[0m" } else { $gray + $line })
      }
      Put $o; $redraw = $false
    }
    if ($auto) {
      if ($ticks -le 0) { break }
      Put ((At ($bx + 3) ($fy + 3)) + $gray + ('The highlighted entry will be executed automatically in {0}s. ' -f [math]::Ceiling($ticks / 10))); $ticks--
    }
    if ([Console]::KeyAvailable) {
      $key = [Console]::ReadKey($true).Key
      if ($auto) { $auto = $false; Put ((At 0 ($fy + 3)) + "$E[2K") }   # any key stops the countdown, like GRUB
      if ($key -eq 'UpArrow' -and $sel -gt 0) { $sel--; $redraw = $true }
      elseif ($key -eq 'DownArrow' -and $sel -lt $items.Count - 1) { $sel++; $redraw = $true }
      elseif ($key -eq 'Enter') { $go = $true }
      elseif ($key -eq 'Q' -or $key -eq 'Escape') { $sel = $items.Count - 1; $go = $true }
    }
    if ($go) { break }
    Start-Sleep -m 100
  }
  $script:entry = $items[$sel]
  Put "$E[0m$E[2J"
  $sel
}
# Dot opens into a full-width line, then fades: the screen "powers on"
function PowerOn {
  $cy = [int]($h / 2); $m = [int]($w / 2)
  Put ((At $m $cy) + (Fg $WHITE) + [char]0x2022); Wait 140
  for ($k = 1; $k -le $m; $k += [math]::Max(2, [int]($m / 10))) { Put ((At ($m - $k) $cy) + (Fg $WHITE) + ($HR * (2 * $k))); Wait 16 }
  foreach ($c in @(@(170, 200, 255), @(90, 110, 160), @(40, 50, 80))) { Put ((At 0 $cy) + (Fg $c) + ($HR * ($w - 1))); Wait 40 }
  Put ((At 0 $cy) + "$E[2K")
}
# systemd-style line with real elapsed time; the message types in while the tag spins
$script:logY = 1
function BootLog($st, $msg) {
  if ($plain) { return }
  $tag = '  OK  '; $color = $GOOD
  if ($st -eq 'info') { $tag = ' INFO '; $color = $CYAN } elseif ($st -eq 'warn') { $tag = ' WARN '; $color = $WARN }
  $pre = (At 1 $script:logY) + (Fg $DIM) + ('[{0,10:0.000000}] ' -f $sw0.Elapsed.TotalSeconds)
  for ($i = 0; $i -lt $msg.Length; $i += 5) {
    Put ($pre + '[' + (Fg $CYAN) + '  ' + $SPIN[($i / 5) % 10] + '   ' + (Fg $DIM) + '] ' + (Fg $INK) + $msg.Substring(0, [math]::Min($msg.Length, $i + 5))); Wait 9
  }
  Put ($pre + '[' + (Fg $color) + $tag + (Fg $DIM) + '] ' + (Fg $INK) + $msg)
  $script:logY++; Wait 45
}

# One run at a time: a second press of the board must not start a parallel setup
$mutex = New-Object Threading.Mutex($false, 'Local\NaknutService')
try { $owned = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owned = $true }   # a previous window was closed mid-run
if (-not $owned) {
  Write-Host 'Naknut Service is already running in another window.' -f Yellow
  $mutex.Dispose(); try { [Console]::CursorVisible = $true } catch {}; [Console]::OutputEncoding = $oe; return
}
# Ctrl+C, a closed menu or an error still restore the console and release the lock
try {
  # ================================ 1. Boot ================================
  if (-not $plain) {
    $choice = BootMenu
    if ($choice -eq 2) { return }
    if ($choice -eq 1) { $script:fast = $true }
    PowerOn
  }
  Phase 1 'BOOT'
  BootLog info "Booting '$script:entry'"
  BootLog ok "PowerShell $($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition))"
  BootLog ok ('Terminal: ' + $(if ($env:WT_SESSION) { 'Windows Terminal' } else { 'Console Host' }) + "  /  $w x $h  /  24-bit color")
  BootLog ok 'Console output encoding set to UTF-8'
  BootLog ok 'HTTPS: TLS 1.2 enabled'
  BootLog ok "Language mode: $($ExecutionContext.SessionState.LanguageMode)"
  BootLog info "Execution policy: $(Get-ExecutionPolicy)"
  BootLog ok "Font loaded: ANSI Shadow ($($FONT.Count) glyphs)"
  BootLog ok 'Reached target: Naknut Service'
  Wait 350
  if (-not $plain) { for ($y = 1; $y -lt $script:logY; $y++) { Put ((At 0 $y) + "$E[2K"); Wait 12 } }

  # ================================ 2. Logo ================================
  $top = $(if ($compact) {1} else {2})
  $tagline = 'Professional Windows Setup & Installation'
  if ($plain) {
    foreach ($word in 'NAKNUT', 'SERVICE') {
      foreach ($row in (Glyphs $word)) { foreach ($k in $MAP.Keys) { $row = $row.Replace([string]$k, [string]$MAP[$k]) }; Write-Host $row -f Cyan }
      Write-Host
    }
    Write-Host $tagline -f Magenta; Write-Host; Write-Host 'SYSTEM CHECK' -f White
  } else {
    Phase 2 'BUILD'; Hint 'press any key to skip'
    $yc = [math]::Max($top, [int](($h - 15) / 2))
    $L1 = NewLogo 'NAKNUT' $yc; $L2 = NewLogo 'SERVICE' ($yc + $wordGap); $Ls = @($L1, $L2)
    PowerUp ($yc + $tagDy)
    BuildLetters $Ls
    FadeLine ($yc + $tagDy)
    Glitch $Ls
    Shine $Ls
    Put (GradText $tagline ($yc + $tagDy))
    Underline ($yc + $tagDy + 1) $tagline.Length
    Wait 450
    SlideUp $Ls $top $tagline
    Put ((At 1 0) + (Fg $CYAN) + $DIAMOND + (Fg $INK) + ' NAKNUT SERVICE')
    SectionRule 'SYSTEM CHECK' ($top + $ruleDy)
  }
  $rowY = $top + $ruleDy + 1

  # ================================ 3. System ================================
  Phase 3 'SYSTEM'; SoundStart

  Pending 0 'OS'
  $os = Get-CimInstance Win32_OperatingSystem
  $displayVersion = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue).DisplayVersion
  $osName = $os.Caption -replace '^Microsoft\s+', ''
  if ($displayVersion) { $osName += " $displayVersion" }
  Row 0 'ok' 'OS' "$osName  /  build $($os.BuildNumber)  /  $($os.OSArchitecture)"

  Pending 1 'CPU'
  $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
  $cpuName = (($cpu.Name -replace '\(R\)|\(TM\)|CPU|\s+@.*$', '') -replace '\s+', ' ').Trim()
  Row 1 'ok' 'CPU' "$cpuName  /  $($cpu.NumberOfCores)C $($cpu.NumberOfLogicalProcessors)T"

  Pending 2 'Memory'
  $memTotal = $os.TotalVisibleMemorySize / 1MB; $memFree = $os.FreePhysicalMemory / 1MB; $memUsed = 1 - $memFree / $memTotal
  Row 2 $(if ($memFree -lt 1) { 'warn' } else { 'ok' }) 'Memory' ('{0:0.0} GB  /  {1:0.0} GB free' -f $memTotal, $memFree) $memUsed ('{0,3:0}%' -f ($memUsed * 100))

  Pending 3 "Disk $env:SystemDrive"
  $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
  $diskTotal = $disk.Size / 1GB; $diskFree = $disk.FreeSpace / 1GB; $diskUsed = 1 - $diskFree / $diskTotal
  Row 3 $(if ($diskFree -lt 10) { 'warn' } else { 'ok' }) "Disk $env:SystemDrive" ('{0:0} GB  /  {1:0} GB free' -f $diskTotal, $diskFree) $diskUsed ('{0,3:0}%' -f ($diskUsed * 100))

  Pending 4 'Account'
  $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  Row 4 'ok' 'Account' ("$env:USERNAME @ $env:COMPUTERNAME  /  " + $(if ($isAdmin) { 'administrator' } else { 'standard user' }))

  # ================================ 4. Network ================================
  Phase 4 'NETWORK'

  Pending 5 'Internet'
  $latency = Latency 'github.com'
  if ($null -ne $latency) { Row 5 'ok' 'Internet' "github.com  /  $latency ms" } else { Row 5 'fail' 'Internet' 'github.com unreachable' }

  Pending 6 'Download'
  $mbps = $null
  if ($null -ne $latency) { $mbps = SpeedTest 6 }
  if ($null -eq $mbps) {
    Row 6 'fail' 'Download' $(if ($null -eq $latency) { 'skipped (no internet)' } else { 'speed test failed' })
  } else {
    $rate = if ($mbps -ge 50) { 'fast' } elseif ($mbps -ge 10) { 'good' } else { 'slow' }
    Row 6 $(if ($mbps -lt 5) { 'warn' } else { 'ok' }) 'Download' ('{0:0.0} Mbps' -f $mbps) (Gauge $mbps) $rate
  }

  Pending 7 'winget'
  $winget = $null
  if (Get-Command winget -ErrorAction SilentlyContinue) { $winget = (& winget --version 2>$null | Select-Object -First 1) }
  if ($winget) { Row 7 'ok' 'winget' "$winget" } else { Row 7 'fail' 'winget' 'not found  /  install App Installer from Microsoft Store' }

  # ================================ 5. Verdict ================================
  Phase 5 'READY'
  $issues = @()
  if ($null -eq $latency) { $issues += 'no internet' }
  if ($diskFree -lt 10) { $issues += 'low disk space' }
  if (-not $winget) { $issues += 'winget missing' }
  $note = 'Check only - no changes were made to this PC.'

  if ($plain) {
    Write-Host
    if ($issues) { Write-Host ('Fix before installing: ' + ($issues -join ', ')) -f Yellow } else { Write-Host 'This PC is ready for installation.' -f Green }
    Write-Host $note -f DarkGray
  } else {
    foreach ($g in .3, .6, .3, 0) { Put ((LogoText $L1 $g) + (LogoText $L2 $g)); Wait 40 }
    Shine $Ls
    if ($issues) { $pill = "   $DOT  ATTENTION   "; $bg = '180;83;9'; $msg = 'Fix before installing: ' + ($issues -join ', ') }
    else { $pill = "   $DOT  READY   "; $bg = '22;163;74'; $msg = 'This PC is ready for installation.' }
    Pill ($rowY + $pillDy) $pill $bg
    SoundEnd (-not $issues)
    if ($issues) { Put ((At (CenterX $msg.Length) ($rowY + $pillDy + 1)) + (Fg $WARN) + $msg) } else { Put (GradText $msg ($rowY + $pillDy + 1)) }
    Put ((At (CenterX $note.Length) ($rowY + $pillDy + 2)) + (Fg $DIM) + $note)
  }

  # ================================ 6-8. Setup ================================
  $summary = @()
  $canSetup = -not ($issues -contains 'no internet' -or $issues -contains 'winget missing')
  if ($canSetup) {
    Nap 1500
    $sectionY = $top + $ruleDy
    $rowY = $sectionY + 1

    Phase 6 'SETUP'; Hint ''
    Section 'SETUP' $sectionY
    $chosen = @(ChooseTools $rowY)

    $gitName = $null; $gitEmail = $null
    if (($chosen | Where-Object { $_.Id -eq 'Git.Git' }) -or (HasCommand 'git')) {
      Section 'GIT IDENTITY' $sectionY
      $preName = ''; $preEmail = ''
      if (HasCommand 'git') { $preName = [string](& git config --global user.name); $preEmail = [string](& git config --global user.email) }
      $gitName = InputBox ($sectionY + 2) 'Your name' 'Shown on every commit you make' 'Please enter at least 2 characters.' $preName 'name'
      if ($null -ne $gitName) { $gitEmail = InputBox ($sectionY + 7) 'Your email' 'Use the email of your GitHub account' "That doesn't look like an email address." $preEmail 'email' }
    }

    if ($chosen.Count) {
      Phase 7 'INSTALL'
      Section 'INSTALL' $sectionY
      if (-not $plain) { Put ((At $rowX ($rowY + $chosen.Count + 1)) + (Fg $WARN) + '!' + (Fg $MUTED) + '  Windows may ask for permission - click Yes to continue.') }
      for ($i = 0; $i -lt $chosen.Count; $i++) {
        $ok = InstallTool $i $chosen[$i]
        $summary += , @($(if ($ok) { 'ok' } else { 'fail' }), $chosen[$i].Label, $script:lastInstall)
      }
      RefreshPath   # new tools are on PATH for the rest of this session
    }

    # Runs whenever the tool is present, so a setup that was quit half-way is finished on the next run
    $restartNeeded = $false
    $docker = IsInstalled ($TOOLS | Where-Object { $_.Id -eq 'Docker.DockerDesktop' })
    $wireshark = IsInstalled ($TOOLS | Where-Object { $_.Id -eq 'WiresharkFoundation.Wireshark' })
    if ($docker -or $wireshark) {
      Phase 7 'CONFIGURE'
      Section 'CONFIGURE' $sectionY
      $r = 0
      if ($docker) {
        $res = ConfigureDocker $r; $r += 3
        if ($res.Restart) { $restartNeeded = $true }
        MergeSummary 'Docker' $res.St $(if ($res.St -eq 'fail') { 'setup incomplete - see CONFIGURE' } elseif ($res.Restart) { 'ready after you restart Windows' } else { 'ready - open Docker Desktop' })
      }
      if ($wireshark) {
        $res = ConfigureWireshark $r
        MergeSummary 'Wireshark' $res.St $(if ($res.St -eq 'ok') { 'live capture ready' } else { 'no live capture - Npcap missing' })
      }
      Nap 1500
    }

    if ($gitName -and $gitEmail) {
      if (HasCommand 'git') {
        & git config --global user.name $gitName
        & git config --global user.email $gitEmail
        $summary += , @($(if ($LASTEXITCODE -eq 0) { 'ok' } else { 'fail' }), 'Identity', "$gitName <$gitEmail>")
      } else { $summary += , @('fail', 'Identity', 'not saved - Git is not installed') }
    }

    if ((HasCommand 'gh') -or (HasCommand 'git')) {
      Section 'GITHUB' $sectionY
      if (AskYesNo ($sectionY + 2) 'Sign in to GitHub now?') {
        $signedIn = SignIn
        RedrawHeader
        $summary += , @($(if ($signedIn) { 'ok' } else { 'warn' }), 'GitHub', $(if ($signedIn) { 'signed in' } else { 'not signed in - you will be asked on your first git push' }))
      } else { $summary += , @('warn', 'GitHub', 'skipped - you will be asked on your first git push') }
    }

    Phase 8 'DONE'
    Section 'SUMMARY' $sectionY
    if (-not $summary.Count) { $summary = , @('ok', 'Setup', 'nothing selected') }
    for ($i = 0; $i -lt $summary.Count; $i++) { Row $i $summary[$i][0] $summary[$i][1] $summary[$i][2] }
    $failed = @($summary | Where-Object { $_[0] -eq 'fail' }).Count
    $pillY = $rowY + $summary.Count + 1
    if ($failed) { $text = 'FINISHED WITH ERRORS'; $bg = '180;83;9' }
    elseif ($restartNeeded) { $text = 'RESTART TO FINISH'; $bg = '180;83;9' }
    else { $text = 'ALL SET'; $bg = '22;163;74' }
    if ($plain) { Write-Host; Write-Host $text -f $(if ($failed -or $restartNeeded) { 'Yellow' } else { 'Green' }) } else { Pill $pillY "   $DOT  $text   " $bg }
    if ($restartNeeded) {
      $msg = 'Restart Windows to finish - nothing restarts on its own.'
      if ($plain) { Write-Host $msg -f Yellow } else { Put ((At (CenterX $msg.Length) ($pillY + 1)) + (Fg $WARN) + $msg) }
    }
  }

  # ================================ Exit ================================
  try { [Console]::CursorVisible = $true } catch {}
  for ($i = 15; $i -ge 0; $i--) {
    if ($plain) { if ($i -eq 15) { Write-Host 'Press any key to exit' -f DarkGray } } else { Hint "press any key to exit ($i)" }
    for ($j = 0; $j -lt 10; $j++) {
      if ([Console]::KeyAvailable) { $null = [Console]::ReadKey($true); $i = -1; break }
      Start-Sleep -m 100; Clock
    }
  }
} finally {
  if (-not $plain) { Put ("$E[0m" + (At 0 ($h - 2))) }
  try { [Console]::CursorVisible = $true } catch {}
  [Console]::OutputEncoding = $oe
  try { $mutex.ReleaseMutex() } catch {}
  $mutex.Dispose()
}
