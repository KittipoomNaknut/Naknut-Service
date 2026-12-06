# Naknut Service intro v5 - boot menu, real boot log, logo show, real pre-install system check.
# ESP32-S3 types one line, this file does the rest. Read-only: nothing on the PC is changed.
# File is pure ASCII on purpose: every non-ASCII glyph is built from [char] codes.
$sw0=[Diagnostics.Stopwatch]::StartNew()
# Console defaults to the OEM codepage: glyphs outside it print as '?'
$oe=[Console]::OutputEncoding;[Console]::OutputEncoding=[Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol=[Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$ui=$Host.UI.RawUI;$ui.BackgroundColor='Black';Clear-Host;$ui.WindowTitle='Naknut Service'
$w=$ui.WindowSize.Width;$h=$ui.WindowSize.Height
$E=[char]27;$script:fast=$false
# Window too small for the full show: ask to maximize and wait up to 8 s before falling back to text mode
if($Host.UI.SupportsVirtualTerminal -and ($w -lt 80 -or $h -lt 28)){
  Write-Host "Window is $w x $h. Maximize it (Win+Up) for the full show, or press any key for text mode." -f DarkGray
  for($i=0;$i -lt 80;$i++){Start-Sleep -m 100;$w=$ui.WindowSize.Width;$h=$ui.WindowSize.Height
    if($w -ge 80 -and $h -ge 28){Start-Sleep -m 300;$w=$ui.WindowSize.Width;$h=$ui.WindowSize.Height;break}
    if([Console]::KeyAvailable){$null=[Console]::ReadKey($true);break}}
  Clear-Host}
# No VT or small window: same checks, printed as plain lines
$plain=(-not $Host.UI.SupportsVirtualTerminal) -or $w -lt 80 -or $h -lt 28
# Layout: full (32+ rows) or compact (28-31 rows, e.g. a default 120x30 Windows Terminal) - row offsets from the logo top
$cmp=$h -lt 32;$gap=$(if($cmp){6}else{7});$tagDy=$(if($cmp){12}else{14});$ruleDy=$(if($cmp){14}else{16});$vDy=$(if($cmp){8}else{9})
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
# NOTE: PowerShell variable names are case-insensitive - never name a local $e, $w or $h (they shadow $E, $w, $h)
function P($ms){if(-not $script:fast){Start-Sleep -m $ms}}   # sleep that never consumes a key (used in the menu)
function Mid($len){[math]::Max(0,[int](($w-$len)/2))}
$SP=0x280B,0x2819,0x2839,0x2838,0x283C,0x2834,0x2826,0x2827,0x2807,0x280F|ForEach-Object{[char]$_}
$P8=0x258F,0x258E,0x258D,0x258C,0x258B,0x258A,0x2589|ForEach-Object{[char]$_}
$CHK=[char]0x2713;$CROSS=[char]0x2717;$HZ=[string][char]0x2500;$DOT=[char]0x25CF;$DIA=[char]0x25C6;$FB=[char]0x2588;$TK=Fg $TRK

# ---- Timing + sound. Any key switches the rest to no-delay, silent mode ----
$script:sec=-1
function Hud{if($plain){return};$n=Get-Date;if($n.Second -ne $script:sec){$script:sec=$n.Second;Out ((At ($w-10) 0)+(Fg $MUT)+$n.ToString('HH:mm:ss'))}}
function Z($ms){Hud;if($script:fast -or $plain){return};if([Console]::KeyAvailable){$null=[Console]::ReadKey($true);$script:fast=$true;return}
  $end=[Environment]::TickCount+$ms;while($true){$r=$end-[Environment]::TickCount;if($r -le 0){break};Start-Sleep -m ([math]::Min($r,30));Hud}}
# Console.Beep blocks for its duration, so sounds stay short
function Snd($f,$d){if($script:fast -or $plain){return};try{[Console]::Beep([int]$f,$d)}catch{}}
# Only two sounds in the show: system check starts (two quick rising notes) and finishes (READY = bright run up, ATTENTION = falling)
function SndStart{Snd 988 45;Snd 1319 60}
function SndEnd($good){if($good){Snd 1319 60;Snd 1568 60;Snd 2093 140}else{Snd 523 120;Snd 392 220}}
function Phase($i,$name){if($plain){return};Out ((At 1 ($h-1))+(' '*24)+(At 1 ($h-1))+(Fg $S1)+"[0$i/05]"+(Fg $MUT)+"  $name")}
function Hint($t){if($plain){return};Out ((At ($w-32) ($h-1))+(' '*30)+(At ($w-2-$t.Length) ($h-1))+(Fg $DIM)+$t)}

# ---- Logo: shadow parts are a darker shade of the same gradient (3D look) ----
function Cell($ch,$t,$wt){if($ch -eq ' '){return ' '};$c=Grad $t;if($ch -ne '#'){$c=Mix $c $SHD .6};if($wt -gt 0){$c=Mix $c $WH $wt};(Fg $c)+$MAP["$ch"]}
function Logo($word,$y){$g=Glyphs $word;$li=@();$i=0;foreach($ch in $word.ToCharArray()){$li+=@($i)*$FONT["$ch"][0].Length;$i++}
  $gw=$g[0].Length;@{G=$g;W=$gw;X=[int](($w-$gw)/2);Y=$y;LI=$li}}
function Col($L,$x,$wt){$s='';$t=$x/($L.W-1);for($r=0;$r -lt 6;$r++){$s+=(At ($L.X+$x) ($L.Y+$r))+(Cell $L.G[$r][$x] $t $wt)};$s}
function DrawS($L,$wt){$s='';for($x=0;$x -lt $L.W;$x++){$s+=Col $L $x $wt};$s}
function Draw($L,$wt){Out (DrawS $L $wt)}
function TagS($tag,$y){$n=[math]::Max(1,$tag.Length-1);$s=At (Mid $tag.Length) $y;for($i=0;$i -lt $tag.Length;$i++){$s+=(Fg (Grad ($i/$n)))+$tag[$i]};$s}
# Energy line: grows from the center outward with a rising power-up sweep
function Energy($y,$k){$m=[int]($w/2);$o='';for($x=0;$x -lt $w-1;$x++){if([math]::Abs($x-$m) -le $k){$o+=(At $x $y)+(Fg (Mix $TRK (Grad ($x/$w)) .8))+$HZ}};$o}
function PowerUp($y){$m=[int]($w/2);for($k=0;$k -le $m;$k+=4){Out (Energy $y $k);Z 12}}
# Letter build: blocks land white-hot in random order, then the shadow frame assembles behind them
function Build($Ls){$B=@{};$max=0;$rnd=New-Object Random
  for($n=0;$n -lt $Ls.Count;$n++){$L=$Ls[$n]
    for($r=0;$r -lt 6;$r++){for($x=0;$x -lt $L.W;$x++){$ch=$L.G[$r][$x];if($ch -eq ' '){continue}
      $base=$n*9+$L.LI[$x]*3;$s=if($ch -eq '#'){$base+$rnd.Next(8)}else{$base+7+$rnd.Next(5)}
      if($s -gt $max){$max=$s};$B[$s]+=,@($n,$x,$r)}}}
  for($f=0;$f -le $max+4;$f++){$o=''
    for($d=0;$d -le 4;$d++){$k=$f-$d;if($B.ContainsKey($k)){foreach($ev in $B[$k]){$L=$Ls[$ev[0]];$o+=(At ($L.X+$ev[1]) ($L.Y+$ev[2]))+(Cell $L.G[$ev[2]][$ev[1]] ($ev[1]/($L.W-1)) (1-$d/4))}}}
    Out $o;Z 18}}
# Glitch: a few rows jump sideways with shifted hue for 4 frames, then snap back
function Glitch($Ls){$rnd=New-Object Random
  for($g=0;$g -lt 4;$g++){$o=''
    foreach($L in $Ls){for($r=0;$r -lt 6;$r++){$dx=0;$hs=0;if($rnd.Next(3) -eq 0){$dx=$rnd.Next(-3,4);$hs=.35}
      $s='';for($x=0;$x -lt $L.W;$x++){$t=$x/($L.W-1);if($hs -gt 0){$t=($t+$hs)%1};$s+=Cell $L.G[$r][$x] $t 0};$o+=(At 0 ($L.Y+$r))+"$E[2K"+(At ($L.X+$dx) ($L.Y+$r))+$s}}
    Out $o;Z 45}
  $o='';foreach($L in $Ls){for($r=0;$r -lt 6;$r++){$o+=(At 0 ($L.Y+$r))+"$E[2K"};$o+=DrawS $L 0};Out $o}
# One light band sweeps across both words
function Shine($Ls){$x0=[math]::Min($Ls[0].X,$Ls[1].X);$x1=[math]::Max($Ls[0].X+$Ls[0].W,$Ls[1].X+$Ls[1].W)
  for($c=$x0-6;$c -lt $x1+6;$c+=2){$o=''
    foreach($L in $Ls){for($q=$c-6;$q -le $c+5;$q++){$lx=$q-$L.X;if($lx -ge 0 -and $lx -lt $L.W){$o+=Col $L $lx ([math]::Max(0,1-[math]::Abs($q-$c)/5)*.85)}}}
    Out $o;Z 10}}
# Slide logo + tagline up to the header position, two rows per frame
function SlideUp($Ls,$to,$tag){while($Ls[0].Y -gt $to){$old=$Ls[0].Y;$ny=[math]::Max($to,$old-2);$o=''
    for($y=$ny;$y -le $old+$tagDy+1;$y++){$o+=(At 0 $y)+"$E[2K"};$Ls[0].Y=$ny;$Ls[1].Y=$ny+$gap
    $o+=(DrawS $Ls[0] 0)+(DrawS $Ls[1] 0)+(TagS $tag ($ny+$tagDy));Out $o;Z 20}}

# ---- Check rows:  icon  LABEL  value (40)  [bar 14] right ----
# Smooth bar: 1/8-cell resolution, each cell keeps its own gradient color
function Bar($frac,$n,$cols){$tot=[int]($frac*$n*8);$full=[math]::Floor($tot/8);$part=$tot%8;$s=''
  for($i=0;$i -lt $n;$i++){if($i -lt $full){$s+=$cols[$i]+$FB}elseif($i -eq $full -and $part -gt 0){$s+=$cols[$i]+$P8[$part-1]}else{$s+=$TK+$HZ}};$s}
$BC=@(0..13|ForEach-Object{Fg (Grad ($_/13))})
$rx=Mid 76;$ry=0
function Fit($s,$n){if($s.Length -gt $n){$s.Substring(0,$n-3)+'...'}else{$s.PadRight($n)}}
function Icon($st){if($st -eq 'ok'){(Fg $OK)+$CHK}elseif($st -eq 'warn'){(Fg $WARN)+'!'}else{(Fg $BAD)+$CROSS}}
function Pending($i,$label){if($plain){return};Out ((At $rx ($ry+$i))+(Fg $S0)+$SP[$i]+'  '+(Fg $MUT)+$label.PadRight(11)+(Fg $DIM)+'probing...');Z 120}
# Row: slides in from the right while fading up, bar charges with a rising tone, then the status icon lands with its sound
function Row($i,$st,$label,$val,$frac,$right){
  if($plain){$tg='[FAIL]';$c='Red';if($st -eq 'ok'){$tg='[ OK ]';$c='Green'}elseif($st -eq 'warn'){$tg='[WARN]';$c='Yellow'}
    Write-Host ('  {0}  {1}{2}  {3}' -f $tg,$label.PadRight(11),$val,$right) -f $c;return}
  $y=$ry+$i;$v=Fit $val $(if($null -eq $frac){56}else{40});$pct=$null;if($right -match '^\s*(\d+)%$'){$pct=[double]$Matches[1]}
  $sl=[math]::Max(0,[math]::Min(16,$w-1-($rx+14+$v.Length)))   # slide distance that never wraps past the window edge
  for($k=4;$k -ge 0;$k--){Out ((At 0 $y)+"$E[2K"+(At ($rx+[int]($k*$sl/4)) $y)+(Fg $S0)+$SP[$k]+'  '+(Fg (Mix $MUT $DIM ($k/4)))+$label.PadRight(11)+(Fg (Mix $TXT $DIM ($k/4)))+$v);Z 14}
  if($null -ne $frac){for($k=1;$k -le 8;$k++){$rt=$(if($null -ne $pct){'{0,3:0}%' -f ($pct*$k/8)}else{$right});Out ((At ($rx+56) $y)+(Bar ($frac*$k/8) 14 $BC)+' '+(Fg $MUT)+$rt);Z 12}}
  Out ((At $rx $y)+(Fg $WH)+$(if($st -eq 'ok'){$CHK}elseif($st -eq 'warn'){'!'}else{$CROSS}));Z 35
  Out ((At $rx $y)+(Icon $st));Z 50}
function Live($i,$val,$frac){Out ((At ($rx+14) ($ry+$i))+(Fg $TXT)+(Fit $val 40)+'  '+(Bar $frac 14 $BC))}

# ---- Real measurements ----
# TCP connect time to port 443 (ICMP ping is often blocked); DNS is resolved first so it is not counted
function Latency($hn){try{$ip=[Net.Dns]::GetHostAddresses($hn)|Where-Object{$_.AddressFamily -eq 'InterNetwork'}|Select-Object -First 1;if(-not $ip){return $null};$best=$null
  for($k=0;$k -lt 3;$k++){$c=New-Object Net.Sockets.TcpClient;$sw=[Diagnostics.Stopwatch]::StartNew();$ar=$c.BeginConnect($ip,443,$null,$null)
    if($ar.AsyncWaitHandle.WaitOne(3000)){$c.EndConnect($ar);$ms=$sw.ElapsedMilliseconds;if($null -eq $best -or $ms -lt $best){$best=$ms}};$c.Close()}
  $best}catch{$null}}
function Gauge($m){if($m -le 1){0}else{[math]::Min(1,[math]::Log10($m)/3)}}   # log scale: 1 Mbps = empty, 1000 Mbps = full
# Download for at most 1.5 s / 25 MB from Cloudflare's speed endpoint; gauge and engine-rev pitch follow the live speed
function SpeedTest($i){$req=$null;$mbps=$null
  try{$req=[Net.HttpWebRequest]::Create('https://speed.cloudflare.com/__down?bytes=25000000');$req.Timeout=5000;$req.ReadWriteTimeout=5000
    $res=$req.GetResponse();$st=$res.GetResponseStream();$buf=New-Object byte[] 65536;$tot=0;$sw=[Diagnostics.Stopwatch]::StartNew();$last=0
    while($sw.ElapsedMilliseconds -lt 1500){$n=$st.Read($buf,0,$buf.Length);if($n -le 0){break};$tot+=$n
      if(-not $plain -and $sw.ElapsedMilliseconds-$last -ge 120){$last=$sw.ElapsedMilliseconds;$m=$tot*8/1e6/$sw.Elapsed.TotalSeconds;$g=Gauge $m
        Live $i ('{0:0.0} Mbps   measuring...' -f $m) $g;Hud}}
    if($sw.Elapsed.TotalSeconds -gt 0){$mbps=$tot*8/1e6/$sw.Elapsed.TotalSeconds}}catch{$mbps=$null}
  finally{if($req){$req.Abort()}}
  $mbps}

# ---- Boot menu (GRUB-style): every entry is real; auto-boots the default after 3 s ----
$script:entry='Naknut Service - System Check'
function BootMenu{
  $items='Naknut Service - System Check','Naknut Service - System Check (no animation)','Exit to PowerShell'
  $sel=0;$auto=$true;$t=30;$redraw=$true;$go=$false
  $G=Fg @(170,170,170);$INV="$E[48;2;220;220;220m$E[38;2;0;0;0m";$bx=2;$bw=$w-4;$by=3;$bh=$h-11;$fy=$by+$bh+2
  Out "$E[2J";$hd='NAKNUT BOOT  version 1.0';$hx=Mid $hd.Length
  for($i=1;$i -le $hd.Length;$i++){Out ((At $hx 1)+$G+$hd.Substring(0,$i));P 12}
  $bt=[char]0x250C+($HZ*($bw-2))+[char]0x2510;$bb=[char]0x2514+($HZ*($bw-2))+[char]0x2518
  for($i=0;$i -lt $bw;$i+=6){$n=[math]::Min(6,$bw-$i);Out ((At ($bx+$i) $by)+$G+$bt.Substring($i,$n)+(At ($bx+$bw-$i-$n) ($by+$bh))+$bb.Substring($bw-$i-$n,$n));P 6}
  for($y=$by+1;$y -lt $by+$bh;$y++){Out ((At $bx $y)+$G+[char]0x2502+(At ($bx+$bw-1) ($by+$bh-($y-$by)))+[char]0x2502);P 8}
  foreach($ln in @("Use the $([char]0x2191) and $([char]0x2193) keys to select which entry is highlighted.",'Press enter to boot the selected entry, or q to exit.')){
    for($i=4;$i -le $ln.Length+3;$i+=4){Out ((At ($bx+3) $fy)+$G+$ln.Substring(0,[math]::Min($i,$ln.Length)));P 6};$fy++}
  $fy-=2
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
  $script:entry=$items[$sel];Out "$E[0m$E[2J"
  $sel}

# ---- Boot log (systemd-style): every line reports something this script really did or read ----
$script:ly=1
function Log($st,$msg){if($plain){return};$tg='  OK  ';$c=$OK;if($st -eq 'info'){$tg=' INFO ';$c=$S0}elseif($st -eq 'warn'){$tg=' WARN ';$c=$WARN}
  $pre=(At 1 $script:ly)+(Fg $DIM)+('[{0,10:0.000000}] ' -f $sw0.Elapsed.TotalSeconds)
  for($i=0;$i -lt $msg.Length;$i+=5){Out ($pre+'['+(Fg $S0)+'  '+$SP[($i/5)%10]+'   '+(Fg $DIM)+'] '+(Fg $TXT)+$msg.Substring(0,[math]::Min($msg.Length,$i+5)));Z 9}
  Out ($pre+'['+(Fg $c)+$tg+(Fg $DIM)+'] '+(Fg $TXT)+$msg);$script:ly++;Z 45}

# ================= 0. Boot =================
if(-not $plain){$choice=BootMenu
  if($choice -eq 2){try{[Console]::CursorVisible=$true}catch{};[Console]::OutputEncoding=$oe;return}
  if($choice -eq 1){$script:fast=$true}}
if(-not $plain){$cy=[int]($h/2);$m=[int]($w/2);Out ((At $m $cy)+(Fg $WH)+[char]0x2022);Z 140
  for($k=1;$k -le $m;$k+=[math]::Max(2,[int]($m/10))){Out ((At ($m-$k) $cy)+(Fg $WH)+($HZ*(2*$k)));Z 16}
  foreach($c in @(@(170,200,255),@(90,110,160),@(40,50,80))){Out ((At 0 $cy)+(Fg $c)+($HZ*($w-1)));Z 40};Out ((At 0 $cy)+"$E[2K")}
Phase 1 'BOOT'
Log info "Booting '$script:entry'"
Log ok "PowerShell $($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition))"
Log ok ('Terminal: '+$(if($env:WT_SESSION){'Windows Terminal'}else{'Console Host'})+"  /  $w x $h  /  24-bit color")
Log ok 'Console output encoding set to UTF-8'
Log ok 'HTTPS: TLS 1.2 enabled'
Log ok "Language mode: $($ExecutionContext.SessionState.LanguageMode)"
Log info "Execution policy: $(Get-ExecutionPolicy)"
Log ok "Font loaded: ANSI Shadow ($($FONT.Count) glyphs)"
Log ok 'Reached target: Naknut Service'
Z 350
if(-not $plain){for($y=1;$y -lt $script:ly;$y++){Out ((At 0 $y)+"$E[2K");Z 12}}

# ================= 1. Logo =================
$top=$(if($cmp){1}else{2});$tag='Professional Windows Setup & Installation'
if($plain){
  foreach($wd in 'NAKNUT','SERVICE'){foreach($row in (Glyphs $wd)){foreach($k in $MAP.Keys){$row=$row.Replace([string]$k,[string]$MAP[$k])};Write-Host $row -f Cyan};Write-Host}
  Write-Host $tag -f Magenta;Write-Host;Write-Host 'SYSTEM CHECK' -f White
}else{
  Phase 2 'BUILD';Hint 'press any key to skip'
  $yc=[math]::Max($top,[int](($h-15)/2))
  $L1=Logo 'NAKNUT' $yc;$L2=Logo 'SERVICE' ($yc+$gap);$Ls=@($L1,$L2)
  PowerUp ($yc+$tagDy)
  Build $Ls
  foreach($k in .5,.25,0){$o='';$m=[int]($w/2);for($x=0;$x -lt $w-1;$x++){$o+=(At $x ($yc+$tagDy))+$(if($k -gt 0){(Fg (Mix $TRK (Grad ($x/$w)) $k))+$HZ}else{' '})};Out $o;Z 40}
  Glitch $Ls
  Shine $Ls
  Out (TagS $tag ($yc+$tagDy));$uw=$tag.Length+6;$ux=Mid $uw
  for($k=0;$k -le [int]($uw/2);$k+=2){$o='';foreach($x in ($ux+[int]($uw/2)-$k),($ux+[int]($uw/2)+$k)){$o+=(At $x ($yc+$tagDy+1))+(Fg (Mix $TRK (Grad (($x-$ux)/$uw)) .7))+$HZ};Out $o;Z 10}
  Z 450
  SlideUp $Ls $top $tag
  Out ((At 1 0)+(Fg $S0)+$DIA+(Fg $TXT)+' NAKNUT SERVICE')
  # Section rule draws left to right with a bright head
  $t='SYSTEM CHECK';$rule=$HZ*(75-$t.Length);$ty=$top+$ruleDy;Out ((At $rx $ty)+(Fg $TXT)+$t+' ')
  for($i=0;$i -lt $rule.Length;$i+=3){$o='';for($j=$i;$j -lt [math]::Min($i+3,$rule.Length);$j++){$o+=(At ($rx+$t.Length+1+$j) $ty)+(Fg (Mix $TRK (Grad ($j/$rule.Length)) .5))+$HZ};Out $o;Z 6}
}
$ry=$top+$ruleDy+1

# ================= 2. System =================
Phase 3 'SYSTEM';SndStart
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
Phase 4 'NETWORK'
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
Phase 5 'READY'
$issues=@();if($null -eq $lat){$issues+='no internet'};if($df -lt 10){$issues+='low disk space'};if(-not $wv){$issues+='winget missing'}
$note='Check only - no changes were made to this PC.'
if($plain){
  Write-Host;if($issues){Write-Host ('Fix before installing: '+($issues -join ', ')) -f Yellow}else{Write-Host 'This PC is ready for installation.' -f Green};Write-Host $note -f DarkGray
}else{
  foreach($g in .3,.6,.3,0){Out ((DrawS $L1 $g)+(DrawS $L2 $g));Z 40};Shine $Ls
  if($issues){$pill="   $DOT  ATTENTION   ";$bg='180;83;9';$msg='Fix before installing: '+($issues -join ', ')}else{$pill="   $DOT  READY   ";$bg='22;163;74';$msg='This PC is ready for installation.'}
  $pl=$pill.Length;$px=Mid $pl
  for($k=2;$k -le $pl+1;$k+=2){$a=[math]::Max(0,[int](($pl-$k)/2));Out ((At ($px+$a) ($ry+$vDy))+"$E[48;2;${bg}m$E[38;2;255;255;255m"+$pill.Substring($a,[math]::Min($k,$pl-$a))+"$E[0m");Z 18};SndEnd (-not $issues)
  if($issues){Out ((At (Mid $msg.Length) ($ry+$vDy+1))+(Fg $WARN)+$msg);}else{Out (TagS $msg ($ry+$vDy+1))}
  Out ((At (Mid $note.Length) ($ry+$vDy+2))+(Fg $DIM)+$note)
}
try{[Console]::CursorVisible=$true}catch{}
for($i=15;$i -ge 0;$i--){if($plain){if($i -eq 15){Write-Host 'Press any key to exit' -f DarkGray}}else{Hint "press any key to exit ($i)"}
  for($j=0;$j -lt 10;$j++){if([Console]::KeyAvailable){$null=[Console]::ReadKey($true);$i=-1;break};Start-Sleep -m 100;Hud}}
if(-not $plain){Out ("$E[0m"+(At 0 ($h-2)))}
[Console]::OutputEncoding=$oe
