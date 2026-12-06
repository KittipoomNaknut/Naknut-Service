# Naknut Service intro v4 - brand intro + real pre-install system check.
# ESP32-S3 types one line, this file does the rest. Read-only: nothing on the PC is changed.
# File is pure ASCII on purpose: every non-ASCII glyph is built from [char] codes.
# Console defaults to the OEM codepage: glyphs outside it print as '?'
$oe=[Console]::OutputEncoding;[Console]::OutputEncoding=[Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol=[Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$ui=$Host.UI.RawUI;$ui.BackgroundColor='Black';Clear-Host;$ui.WindowTitle='Naknut Service'
$w=$ui.WindowSize.Width;$h=$ui.WindowSize.Height
$E=[char]27;$script:fast=$false
# No VT or small window: same checks, printed as plain lines
$plain=(-not $Host.UI.SupportsVirtualTerminal) -or $w -lt 80 -or $h -lt 32
try{[Console]::CursorVisible=$false}catch{}

# ---- Font: ANSI Shadow, encoded  # = full block, = | a b c d = double-line box parts ----
$FONT=@{
N='###b   ##b','####b  ##|','##a##b ##|','##|c##b##|','##| c####|','c=d  c===d'
A=' #####b ','##a==##b','#######|','##a==##|','##|  ##|','c=d  c=d'
K='##b  ##b','##| ##ad','#####ad ','##a=##b ','##|  ##b','c=d  c=d'
U='##b   ##b','##|   ##|','##|   ##|','##|   ##|','c######ad',' c=====d '
T='########b','c==##a==d','   ##|   ','   ##|   ','   ##|   ','   c=d   '
S='#######b','##a====d','#######b','c====##|','#######|','c======d'
E='#######b','##a====d','#####b  ','##a==d  ','#######b','c======d'
R='######b ','##a==##b','######ad','##a==##b','##|  ##|','c=d  c=d'
V='##b   ##b','##|   ##|','##|   ##|','c##b ##ad',' c####ad ','  c===d  '
I='##b','##|','##|','##|','##|','c=d'
C=' ######b','##a====d','##|     ','##|     ','c######b',' c=====d'
}
$MAP=@{'#'=[char]0x2588;'='=[char]0x2550;'|'=[char]0x2551;'a'=[char]0x2554;'b'=[char]0x2557;'c'=[char]0x255A;'d'=[char]0x255D}
function Glyphs($word){$o=@('','','','','','');foreach($ch in $word.ToCharArray()){$f=$FONT["$ch"];for($r=0;$r -lt 6;$r++){$o[$r]+=$f[$r]}};$o}

# ---- Palette (cyan -> violet -> pink) + status colors ----
$S0=34,211,238;$S1=139,92,246;$S2=236,72,153;$WH=255,255,255;$SHD=12,10,24
$TXT=226,232,240;$MUT=148,163,184;$DIM=71,85,105;$TRK=30,41,59;$OK=34,197,94;$WARN=245,158,11;$BAD=239,68,68
function Mix($a,$b,$t){@([int]($a[0]+($b[0]-$a[0])*$t),[int]($a[1]+($b[1]-$a[1])*$t),[int]($a[2]+($b[2]-$a[2])*$t))}
function Grad($t){if($t -lt 0){$t=0};if($t -gt 1){$t=1};if($t -lt .5){Mix $S0 $S1 ($t*2)}else{Mix $S1 $S2 (($t-.5)*2)}}
function Fg($c){"$E[38;2;$($c[0]);$($c[1]);$($c[2])m"}
function At($x,$y){"$E[$($y+1);$($x+1)H"}
function Out($s){[Console]::Write($s)}
function Mid($len){[math]::Max(0,[int](($w-$len)/2))}
$SP=0x280B,0x2819,0x2839,0x2838,0x283C,0x2834,0x2826,0x2827,0x2807,0x280F|ForEach-Object{[char]$_}
$P8=0x258F,0x258E,0x258D,0x258C,0x258B,0x258A,0x2589|ForEach-Object{[char]$_}
$CHK=[char]0x2713;$CROSS=[char]0x2717;$HZ=[string][char]0x2500;$DOT=[char]0x25CF;$DIA=[char]0x25C6;$FB=[char]0x2588;$TK=Fg $TRK

# ---- Timing: live clock top-right; any key switches the rest to no-delay mode ----
$script:sec=-1
function Hud{if($plain){return};$n=Get-Date;if($n.Second -ne $script:sec){$script:sec=$n.Second;Out ((At ($w-10) 0)+(Fg $MUT)+$n.ToString('HH:mm:ss'))}}
function Z($ms){Hud;if($script:fast -or $plain){return};if([Console]::KeyAvailable){$null=[Console]::ReadKey($true);$script:fast=$true;return}
  $end=[Environment]::TickCount+$ms;while($true){$r=$end-[Environment]::TickCount;if($r -le 0){break};Start-Sleep -m ([math]::Min($r,30));Hud}}
function Chime($notes){if($script:fast -or $plain){return};try{foreach($f in $notes){[Console]::Beep($f,70)}}catch{}}
function Phase($i,$name){if($plain){return};Out ((At 1 ($h-1))+(' '*24)+(At 1 ($h-1))+(Fg $S1)+"[0$i/04]"+(Fg $MUT)+"  $name")}
function Hint($t){if($plain){return};Out ((At ($w-32) ($h-1))+(' '*30)+(At ($w-2-$t.Length) ($h-1))+(Fg $DIM)+$t)}

# ---- Logo: shadow parts are a darker shade of the same gradient (3D look) ----
function Cell($ch,$t,$wt){if($ch -eq ' '){return ' '};$c=Grad $t;if($ch -ne '#'){$c=Mix $c $SHD .6};if($wt -gt 0){$c=Mix $c $WH $wt};(Fg $c)+$MAP["$ch"]}
function Logo($word,$y){$g=Glyphs $word;$li=@();$i=0;foreach($ch in $word.ToCharArray()){$li+=@($i)*$FONT["$ch"][0].Length;$i++}
  $gw=$g[0].Length;@{G=$g;W=$gw;X=[int](($w-$gw)/2);Y=$y;LI=$li}}
function Col($L,$x,$wt){$s='';$t=$x/($L.W-1);for($r=0;$r -lt 6;$r++){$s+=(At ($L.X+$x) ($L.Y+$r))+(Cell $L.G[$r][$x] $t $wt)};$s}
function Draw($L,$wt){$s='';for($x=0;$x -lt $L.W;$x++){$s+=Col $L $x $wt};Out $s}
# Letter build: blocks land white-hot in random order, then the shadow frame assembles behind them
function Build($Ls){$B=@{};$max=0;$rnd=New-Object Random
  for($n=0;$n -lt $Ls.Count;$n++){$L=$Ls[$n]
    for($r=0;$r -lt 6;$r++){for($x=0;$x -lt $L.W;$x++){$ch=$L.G[$r][$x];if($ch -eq ' '){continue}
      $base=$n*9+$L.LI[$x]*3;$s=if($ch -eq '#'){$base+$rnd.Next(8)}else{$base+7+$rnd.Next(5)}
      if($s -gt $max){$max=$s};$B[$s]+=,@($n,$x,$r)}}}
  for($f=0;$f -le $max+4;$f++){$o=''
    for($d=0;$d -le 4;$d++){$k=$f-$d;if($B.ContainsKey($k)){foreach($e in $B[$k]){$L=$Ls[$e[0]];$o+=(At ($L.X+$e[1]) ($L.Y+$e[2]))+(Cell $L.G[$e[2]][$e[1]] ($e[1]/($L.W-1)) (1-$d/4))}}}
    Out $o;Z 22}}
# One light band sweeps across both words while the tagline types underneath
function ShineType($Ls,$tag,$ty){$x0=[math]::Min($Ls[0].X,$Ls[1].X);$x1=[math]::Max($Ls[0].X+$Ls[0].W,$Ls[1].X+$Ls[1].W)
  $tx=Mid $tag.Length;$ti=0;$n=[math]::Max(1,$tag.Length-1)
  for($c=$x0-6;$c -lt $x1+6;$c+=2){$o=''
    foreach($L in $Ls){for($q=$c-6;$q -le $c+5;$q++){$lx=$q-$L.X;if($lx -ge 0 -and $lx -lt $L.W){$o+=Col $L $lx ([math]::Max(0,1-[math]::Abs($q-$c)/5)*.85)}}}
    for($j=0;$j -lt 2 -and $ti -lt $tag.Length;$j++){$o+=(At ($tx+$ti) $ty)+(Fg (Grad ($ti/$n)))+$tag[$ti];$ti++}
    Out $o;Z 12}
  $o='';for(;$ti -lt $tag.Length;$ti++){$o+=(At ($tx+$ti) $ty)+(Fg (Grad ($ti/$n)))+$tag[$ti]};Out $o}

# ---- Check rows:  icon  LABEL  value (40)  [bar 14] right ----
# Smooth bar: 1/8-cell resolution, each cell keeps its own gradient color
function Bar($frac,$n,$cols){$tot=[int]($frac*$n*8);$full=[math]::Floor($tot/8);$part=$tot%8;$s=''
  for($i=0;$i -lt $n;$i++){if($i -lt $full){$s+=$cols[$i]+$FB}elseif($i -eq $full -and $part -gt 0){$s+=$cols[$i]+$P8[$part-1]}else{$s+=$TK+$HZ}};$s}
$BC=@(0..13|ForEach-Object{Fg (Grad ($_/13))})
$rx=Mid 76;$ry=0
function Fit($s,$n){if($s.Length -gt $n){$s.Substring(0,$n-3)+'...'}else{$s.PadRight($n)}}
function Icon($st){if($st -eq 'ok'){(Fg $OK)+$CHK}elseif($st -eq 'warn'){(Fg $WARN)+'!'}else{(Fg $BAD)+$CROSS}}
function Pending($i,$label){if($plain){return};Out ((At $rx ($ry+$i))+(Fg $S0)+$SP[$i]+'  '+(Fg $MUT)+$label.PadRight(11)+(Fg $DIM)+'checking...');Z 160}
function Row($i,$st,$label,$val,$frac,$right){
  if($plain){$tg='[FAIL]';$c='Red';if($st -eq 'ok'){$tg='[ OK ]';$c='Green'}elseif($st -eq 'warn'){$tg='[WARN]';$c='Yellow'}
    Write-Host ('  {0}  {1}{2}  {3}' -f $tg,$label.PadRight(11),$val,$right) -f $c;return}
  Out ((At 0 ($ry+$i))+"$E[2K"+(At $rx ($ry+$i))+(Icon $st)+'  '+(Fg $MUT)+$label.PadRight(11)+(Fg $TXT)+(Fit $val 40))
  if($null -ne $frac){for($k=1;$k -le 8;$k++){Out ((At ($rx+56) ($ry+$i))+(Bar ($frac*$k/8) 14 $BC)+' '+(Fg $MUT)+$right);Z 18}}}
function Live($i,$val,$frac){Out ((At ($rx+14) ($ry+$i))+(Fg $TXT)+(Fit $val 40)+'  '+(Bar $frac 14 $BC))}

# ---- Real measurements ----
# TCP connect time to port 443 (ICMP ping is often blocked); DNS is resolved first so it is not counted
function Latency($hn){try{$ip=[Net.Dns]::GetHostAddresses($hn)|Where-Object{$_.AddressFamily -eq 'InterNetwork'}|Select-Object -First 1;if(-not $ip){return $null};$best=$null
  for($k=0;$k -lt 3;$k++){$c=New-Object Net.Sockets.TcpClient;$sw=[Diagnostics.Stopwatch]::StartNew();$ar=$c.BeginConnect($ip,443,$null,$null)
    if($ar.AsyncWaitHandle.WaitOne(3000)){$c.EndConnect($ar);$ms=$sw.ElapsedMilliseconds;if($null -eq $best -or $ms -lt $best){$best=$ms}};$c.Close()}
  $best}catch{$null}}
function Gauge($m){if($m -le 1){0}else{[math]::Min(1,[math]::Log10($m)/3)}}   # log scale: 1 Mbps = empty, 1000 Mbps = full
# Download for at most 2 s / 25 MB from Cloudflare's speed endpoint, redrawing the gauge as bytes arrive
function SpeedTest($i){$req=$null;$mbps=$null
  try{$req=[Net.HttpWebRequest]::Create('https://speed.cloudflare.com/__down?bytes=25000000');$req.Timeout=5000;$req.ReadWriteTimeout=5000
    $res=$req.GetResponse();$st=$res.GetResponseStream();$buf=New-Object byte[] 65536;$tot=0;$sw=[Diagnostics.Stopwatch]::StartNew();$last=0
    while($sw.ElapsedMilliseconds -lt 2000){$n=$st.Read($buf,0,$buf.Length);if($n -le 0){break};$tot+=$n
      if(-not $plain -and $sw.ElapsedMilliseconds-$last -ge 100){$last=$sw.ElapsedMilliseconds;$m=$tot*8/1e6/$sw.Elapsed.TotalSeconds;Live $i ('{0:0.0} Mbps   measuring...' -f $m) (Gauge $m);Hud}}
    if($sw.Elapsed.TotalSeconds -gt 0){$mbps=$tot*8/1e6/$sw.Elapsed.TotalSeconds}}catch{$mbps=$null}
  finally{if($req){$req.Abort()}}
  $mbps}

# ---- Boot menu (GRUB-style): every entry is real; auto-boots the default after 5 s ----
function BootMenu{
  $items='Naknut Service - System Check','Naknut Service - System Check (no animation)','Exit to PowerShell'
  $sel=0;$auto=$true;$t=50;$redraw=$true;$go=$false
  $G=Fg @(170,170,170);$INV="$E[48;2;220;220;220m$E[38;2;0;0;0m";$bx=2;$bw=$w-4;$by=3;$bh=$h-11;$fy=$by+$bh+2
  Out "$E[2J";$hd='NAKNUT BOOT  version 1.0';Out ((At (Mid $hd.Length) 1)+$G+$hd)
  $o=(At $bx $by)+$G+[char]0x250C+($HZ*($bw-2))+[char]0x2510
  for($y=$by+1;$y -lt $by+$bh;$y++){$o+=(At $bx $y)+[char]0x2502+(At ($bx+$bw-1) $y)+[char]0x2502}
  $o+=(At $bx ($by+$bh))+[char]0x2514+($HZ*($bw-2))+[char]0x2518
  $o+=(At ($bx+3) $fy)+"Use the $([char]0x2191) and $([char]0x2193) keys to select which entry is highlighted."
  $o+=(At ($bx+3) ($fy+1))+'Press enter to boot the selected entry, or q to exit.';Out $o
  while($true){
    if($redraw){$o='';for($i=0;$i -lt $items.Count;$i++){$l=$(if($i -eq $sel){'*'}else{' '})+$items[$i];$l=$l.PadRight($bw-4)
        $o+=(At ($bx+2) ($by+1+$i))+$(if($i -eq $sel){$INV+$l+"$E[0m"}else{$G+$l})};Out $o;$redraw=$false}
    if($auto){if($t -le 0){break};Out ((At ($bx+3) ($fy+3))+$G+('The highlighted entry will be executed automatically in {0}s. ' -f [math]::Ceiling($t/10)));$t--}
    if([Console]::KeyAvailable){$k=[Console]::ReadKey($true).Key
      if($auto){$auto=$false;Out ((At 0 ($fy+3))+"$E[2K")}
      if($k -eq 'UpArrow' -and $sel -gt 0){$sel--;$redraw=$true}
      elseif($k -eq 'DownArrow' -and $sel -lt $items.Count-1){$sel++;$redraw=$true}
      elseif($k -eq 'Enter'){$go=$true}
      elseif($k -eq 'Q' -or $k -eq 'Escape'){$sel=$items.Count-1;$go=$true}}
    if($go){break};Start-Sleep -m 100}
  Out ("$E[0m$E[2J"+(At 2 1)+$G+"Booting '$($items[$sel])'");Start-Sleep -m 700;Out "$E[0m$E[2J"
  $sel}

# ================= 1. Logo =================
if(-not $plain){$choice=BootMenu
  if($choice -eq 2){try{[Console]::CursorVisible=$true}catch{};[Console]::OutputEncoding=$oe;return}
  if($choice -eq 1){$script:fast=$true}}
$top=2
if($plain){
  foreach($wd in 'NAKNUT','SERVICE'){foreach($row in (Glyphs $wd)){foreach($k in $MAP.Keys){$row=$row.Replace([string]$k,[string]$MAP[$k])};Write-Host $row -f Cyan};Write-Host}
  Write-Host 'Professional Windows Setup & Installation' -f Magenta;Write-Host;Write-Host 'SYSTEM CHECK' -f White
}else{
  Out ((At 1 0)+(Fg $S0)+$DIA+(Fg $TXT)+' NAKNUT SERVICE');Hint 'press any key to skip';Phase 1 'BUILD'
  $L1=Logo 'NAKNUT' $top;$L2=Logo 'SERVICE' ($top+7);$Ls=@($L1,$L2)
  Build $Ls;Chime 523,659,784,1047
  ShineType $Ls 'Professional Windows Setup & Installation' ($top+14)
  $t='SYSTEM CHECK';$rule=$HZ*(75-$t.Length);$o=(At $rx ($top+16))+(Fg $TXT)+$t+' '
  for($i=0;$i -lt $rule.Length;$i++){$o+=(Fg (Mix $TRK (Grad ($i/$rule.Length)) .5))+$rule[$i]};Out $o
}
$ry=$top+17

# ================= 2. System =================
Phase 2 'SYSTEM'
Pending 0 'OS'
$os=Get-CimInstance Win32_OperatingSystem
$dv=(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue).DisplayVersion
$on=($os.Caption -replace '^Microsoft\s+','');if($dv){$on+=" $dv"}
Row 0 'ok' 'OS' "$on  /  build $($os.BuildNumber)  /  $($os.OSArchitecture)"

Pending 1 'CPU'
$p=Get-CimInstance Win32_Processor|Select-Object -First 1
$pn=(($p.Name -replace '\(R\)|\(TM\)|CPU|\s+@.*$','') -replace '\s+',' ').Trim()
Row 1 'ok' 'CPU' "$pn  /  $($p.NumberOfCores)C $($p.NumberOfLogicalProcessors)T"

Pending 2 'Memory'
$mt=$os.TotalVisibleMemorySize/1MB;$mf=$os.FreePhysicalMemory/1MB;$mu=1-$mf/$mt
Row 2 $(if($mf -lt 1){'warn'}else{'ok'}) 'Memory' ('{0:0.0} GB  /  {1:0.0} GB free' -f $mt,$mf) $mu ('{0,3:0}%' -f ($mu*100))

Pending 3 "Disk $env:SystemDrive"
$dk=Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
$dt=$dk.Size/1GB;$df=$dk.FreeSpace/1GB;$du=1-$df/$dt
Row 3 $(if($df -lt 10){'warn'}else{'ok'}) "Disk $env:SystemDrive" ('{0:0} GB  /  {1:0} GB free' -f $dt,$df) $du ('{0,3:0}%' -f ($du*100))

Pending 4 'Account'
$adm=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
Row 4 'ok' 'Account' ("$env:USERNAME @ $env:COMPUTERNAME  /  "+$(if($adm){'administrator'}else{'standard user'}))

# ================= 3. Network =================
Phase 3 'NETWORK'
Pending 5 'Internet'
$lat=Latency 'github.com'
if($null -ne $lat){Row 5 'ok' 'Internet' "github.com  /  $lat ms"}else{Row 5 'fail' 'Internet' 'github.com unreachable'}

Pending 6 'Download'
$mbps=$null;if($null -ne $lat){$mbps=SpeedTest 6}
if($null -eq $mbps){Row 6 'fail' 'Download' $(if($null -eq $lat){'skipped (no internet)'}else{'speed test failed'})}
else{$rate=if($mbps -ge 50){'fast'}elseif($mbps -ge 10){'good'}else{'slow'};Row 6 $(if($mbps -lt 5){'warn'}else{'ok'}) 'Download' ('{0:0.0} Mbps' -f $mbps) (Gauge $mbps) $rate}

Pending 7 'winget'
$wv=$null;if(Get-Command winget -ErrorAction SilentlyContinue){$wv=(& winget --version 2>$null|Select-Object -First 1)}
if($wv){Row 7 'ok' 'winget' "$wv"}else{Row 7 'fail' 'winget' 'not found  /  install App Installer from Microsoft Store'}

# ================= 4. Verdict =================
Phase 4 'READY'
$issues=@();if($null -eq $lat){$issues+='no internet'};if($df -lt 10){$issues+='low disk space'};if(-not $wv){$issues+='winget missing'}
$note='Check only - no changes were made to this PC.'
if($plain){
  Write-Host;if($issues){Write-Host ('Fix before installing: '+($issues -join ', ')) -f Yellow}else{Write-Host 'This PC is ready for installation.' -f Green};Write-Host $note -f DarkGray
}else{
  foreach($g in .3,.6,.3,0){Draw $L1 $g;Draw $L2 $g;Z 40}
  if($issues){$pill="   $DOT  ATTENTION   ";$bg='180;83;9';$msg='Fix before installing: '+($issues -join ', ')}else{$pill="   $DOT  READY   ";$bg='22;163;74';$msg='This PC is ready for installation.'}
  Out ((At (Mid $pill.Length) ($ry+9))+"$E[48;2;${bg}m$E[38;2;255;255;255m"+$pill+"$E[0m")
  if($issues){Out ((At (Mid $msg.Length) ($ry+10))+(Fg $WARN)+$msg)}else{Chime 784,1047,1319;$n=$msg.Length-1;$o=At (Mid $msg.Length) ($ry+10);for($i=0;$i -lt $msg.Length;$i++){$o+=(Fg (Grad ($i/$n)))+$msg[$i]};Out $o}
  Out ((At (Mid $note.Length) ($ry+11))+(Fg $DIM)+$note)
}
try{[Console]::CursorVisible=$true}catch{}
for($i=15;$i -ge 0;$i--){if($plain){if($i -eq 15){Write-Host 'Press any key to exit' -f DarkGray}}else{Hint "press any key to exit ($i)"}
  for($j=0;$j -lt 10;$j++){if([Console]::KeyAvailable){$null=[Console]::ReadKey($true);$i=-1;break};Start-Sleep -m 100;Hud}}
if(-not $plain){Out ("$E[0m"+(At 0 ($h-2)))}
[Console]::OutputEncoding=$oe
