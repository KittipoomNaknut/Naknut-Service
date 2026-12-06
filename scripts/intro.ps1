# Naknut Service: boot menu, boot log, logo show and a real, read-only pre-install system check.
# The ESP32-S3 types one line that downloads and runs this file. Nothing on the PC is changed.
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
  Put ((At 1 ($h - 1)) + (' ' * 24) + (At 1 ($h - 1)) + (Fg $VIOLET) + "[0$i/05]" + (Fg $MUTED) + "  $name")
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

# ================================ 1. Boot ================================
if (-not $plain) {
  $choice = BootMenu
  if ($choice -eq 2) { try { [Console]::CursorVisible = $true } catch {}; [Console]::OutputEncoding = $oe; return }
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
  # Pill stamps open from its center
  $pl = $pill.Length; $px = CenterX $pl
  for ($k = 2; $k -le $pl + 1; $k += 2) {
    $a = [math]::Max(0, [int](($pl - $k) / 2))
    Put ((At ($px + $a) ($rowY + $pillDy)) + "$E[48;2;${bg}m$E[38;2;255;255;255m" + $pill.Substring($a, [math]::Min($k, $pl - $a)) + "$E[0m"); Wait 18
  }
  SoundEnd (-not $issues)
  if ($issues) { Put ((At (CenterX $msg.Length) ($rowY + $pillDy + 1)) + (Fg $WARN) + $msg) } else { Put (GradText $msg ($rowY + $pillDy + 1)) }
  Put ((At (CenterX $note.Length) ($rowY + $pillDy + 2)) + (Fg $DIM) + $note)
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
if (-not $plain) { Put ("$E[0m" + (At 0 ($h - 2))) }
[Console]::OutputEncoding = $oe
