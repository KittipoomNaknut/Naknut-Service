# Naknut Service intro v3 - ESP32-S3 types one line, this file does the show.
# 24-bit color via VT sequences (Windows Terminal / Win10+ console). Press any key to skip animations.
# File is pure ASCII on purpose: every non-ASCII glyph is built from [char] codes.
# Console defaults to the OEM codepage: anything outside it (check marks, spinner, rounded corners) prints as '?'
$oe=[Console]::OutputEncoding;[Console]::OutputEncoding=[Text.Encoding]::UTF8
$ui=$Host.UI.RawUI;$ui.BackgroundColor='Black';Clear-Host
$w=$ui.WindowSize.Width;$h=$ui.WindowSize.Height
$E=[char]27;$rnd=New-Object Random;$script:fast=$false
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

# ---- Fallback: no VT support or window too small -> plain banner ----
if(-not $Host.UI.SupportsVirtualTerminal -or $w -lt 72 -or $h -lt 30){
  foreach($wd in 'NAKNUT','SERVICE'){foreach($row in (Glyphs $wd)){foreach($k in $MAP.Keys){$row=$row.Replace([string]$k,[string]$MAP[$k])};Write-Host $row -f Cyan};Write-Host}
  Write-Host 'Naknut Service is ready.  (Demo only - nothing was installed or changed.)' -f Green
  try{[Console]::CursorVisible=$true}catch{};[Console]::OutputEncoding=$oe
  return
}

# ---- Palette (cyan -> violet -> pink) ----
$S0=34,211,238;$S1=139,92,246;$S2=236,72,153;$WH=255,255,255;$SHD=12,10,24
$TXT=226,232,240;$MUT=148,163,184;$DIM=71,85,105;$OK=34,197,94;$TRK=30,41,59
function Mix($a,$b,$t){@([int]($a[0]+($b[0]-$a[0])*$t),[int]($a[1]+($b[1]-$a[1])*$t),[int]($a[2]+($b[2]-$a[2])*$t))}
function Grad($t){if($t -lt 0){$t=0};if($t -gt 1){$t=1};if($t -lt .5){Mix $S0 $S1 ($t*2)}else{Mix $S1 $S2 (($t-.5)*2)}}
function Fg($c){"$E[38;2;$($c[0]);$($c[1]);$($c[2])m"}
function At($x,$y){"$E[$($y+1);$($x+1)H"}
function Out($s){[Console]::Write($s)}
function Mid($len){[math]::Max(0,[int](($w-$len)/2))}
$SP=0x280B,0x2819,0x2839,0x2838,0x283C,0x2834,0x2826,0x2827,0x2807,0x280F|ForEach-Object{[char]$_}
$P8=0x258F,0x258E,0x258D,0x258C,0x258B,0x258A,0x2589|ForEach-Object{[char]$_}
$CHK=[char]0x2713;$HZ=[string][char]0x2500;$VT=[char]0x2502;$DOT=[char]0x25CF;$DIA=[char]0x25C6;$FB=[char]0x2588
$DM=Fg $TRK;$TK=$DM

# ---- HUD: live clock (top-right) + activity scanner on the last row, ticked from every wait ----
$script:lh=0;$script:sec=-1;$script:scan=$true
function Hud{$t=[math]::Abs([Environment]::TickCount);if($t-$script:lh -lt 33){return};$script:lh=$t
  $n=Get-Date;if($n.Second -ne $script:sec){$script:sec=$n.Second;Out ((At ($w-10) 0)+(Fg $MUT)+$n.ToString('HH:mm:ss'))}
  if(-not $script:scan){return}
  $p=[int](($t/9)%($w+16));$s=At 1 ($h-1)
  for($x=1;$x -lt $w-1;$x++){$d=$p-$x;if($d -ge 0 -and $d -lt 16){$s+=(Fg (Mix $TRK (Grad ($x/$w)) (1-$d/16)))+$HZ}else{$s+=$DM+$HZ}}
  Out $s}
# Wait, keeping the HUD alive; any key switches the rest of the show to no-delay mode
function Z($ms){Hud;if($script:fast){return};if([Console]::KeyAvailable){$null=[Console]::ReadKey($true);$script:fast=$true;return}
  $end=[Environment]::TickCount+$ms;while($true){$r=$end-[Environment]::TickCount;if($r -le 0){break};Start-Sleep -m ([math]::Min($r,30));Hud}}
function Chime($notes){if($script:fast){return};try{foreach($f in $notes){[Console]::Beep($f,70)}}catch{}}
function Phase($i,$name){Out ((At (Mid 30) ($h-2))+(' '*30)+(At (Mid (9+$name.Length)) ($h-2))+(Fg $S1)+"[0$i/05]"+(Fg $MUT)+"  $name")}

# ---- Logo: shadow parts are a darker shade of the same gradient (3D look) ----
function Cell($ch,$t,$wt){if($ch -eq ' '){return ' '};$c=Grad $t;if($ch -ne '#'){$c=Mix $c $SHD .6};if($wt -gt 0){$c=Mix $c $WH $wt};(Fg $c)+$MAP["$ch"]}
function Logo($word,$y){$g=Glyphs $word;$li=@();$i=0;foreach($ch in $word.ToCharArray()){$li+=@($i)*$FONT["$ch"][0].Length;$i++}
  $gw=$g[0].Length;@{G=$g;W=$gw;X=[int](($w-$gw)/2);Y=$y;LI=$li}}
function Col($L,$x,$wt){$s='';$t=$x/($L.W-1);for($r=0;$r -lt 6;$r++){$s+=(At ($L.X+$x) ($L.Y+$r))+(Cell $L.G[$r][$x] $t $wt)};$s}
function Draw($L,$wt){$s='';for($x=0;$x -lt $L.W;$x++){$s+=Col $L $x $wt};Out $s}
function IsGlyph($x,$y){foreach($L in $Ls){$lx=$x-$L.X;$ly=$y-$L.Y;if($lx -ge 0 -and $lx -lt $L.W -and $ly -ge 0 -and $ly -lt 6 -and $L.G[$ly][$lx] -ne ' '){return $true}};$false}
# Letter build: blocks land white-hot in random order, then the shadow frame assembles behind them.
# Letters overlap in time (stagger 3 frames), and the second word starts while the first is still building.
function Build($Ls){$B=@{};$max=0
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

# ---- Text + bars ----
function TypeAt($x,$y,$txt,$c,$ms){Out (At $x $y);foreach($ch in $txt.ToCharArray()){Out ((Fg $c)+$ch);Z $ms}}
function TypeG($x,$y,$txt,$ms){Out (At $x $y);$n=[math]::Max(1,$txt.Length-1);for($i=0;$i -lt $txt.Length;$i++){Out ((Fg (Grad ($i/$n)))+$txt[$i]);Z $ms}}
# Smooth bar: 1/8-cell resolution, each cell keeps its own gradient color
function Bar($frac,$n,$cols){$tot=[int]($frac*$n*8);$full=[math]::Floor($tot/8);$part=$tot%8;$s=''
  for($i=0;$i -lt $n;$i++){if($i -lt $full){$s+=$cols[$i]+$FB}elseif($i -eq $full -and $part -gt 0){$s+=$cols[$i]+$P8[$part-1]}else{$s+=$TK+$HZ}};$s}
function Cols($n){,@(0..($n-1)|ForEach-Object{Fg (Grad ($_/($n-1)))})}
$BCo=Cols 46;$BCm=Cols 22
function Step($x,$y,$label,$ms){$t0=Get-Date;$i=0
  while(((Get-Date)-$t0).TotalMilliseconds -lt $ms -and -not $script:fast){Out ((At $x $y)+(Fg $S0)+$SP[$i%10]+'  '+(Fg $MUT)+$label);$i++;Z 70}
  Out ((At $x $y)+(Fg $OK)+$CHK+'  '+(Fg $TXT)+$label.PadRight(40)+(Fg $DIM)+('{0:0.00}s' -f ((Get-Date)-$t0).TotalSeconds))}
function BootBar($x,$y,$a,$b){for($k=1;$k -le 6;$k++){Out ((At $x $y)+(Bar ($a+($b-$a)*$k/6) 46 $BCo));Z 15}}

# ================= 0. Frame =================
$tt='Naknut Service';for($i=1;$i -le $tt.Length;$i++){$ui.WindowTitle=$tt.Substring(0,$i)+'_';Start-Sleep -m 20};$ui.WindowTitle=$tt
Out ((At 1 0)+(Fg $S0)+$DIA+(Fg $TXT)+' NAKNUT SERVICE'+(Fg $DIM)+'  v3')
$mid=[int]($w/2);for($k=0;$k -le $mid;$k+=3){$o='';for($j=$k;$j -lt $k+3;$j++){foreach($x in ($mid-$j),($mid+$j)){if($x -ge 1 -and $x -le $w-2){$o+=(At $x 1)+(Fg (Mix $TRK (Grad ($x/$w)) .55))+$HZ}}};Out $o;Z 8}
$sid='session {0:X4}-{1:X4}' -f $rnd.Next(65536),$rnd.Next(65536);$hint='press any key to skip'
Out ((At 1 ($h-2))+(Fg $DIM)+$sid+(At ($w-2-$hint.Length) ($h-2))+$hint)

# ================= 1. Boot =================
Phase 1 'BOOT'
$bx=Mid 52;$by=[math]::Max(3,[int]($h/2)-5)
TypeAt $bx $by 'naknut-service' $TXT 25;Out ((Fg $DIM)+'  ::  secure session')
$os=Get-CimInstance Win32_OperatingSystem;$cpu=(Get-CimInstance Win32_Processor|Select-Object -First 1).Name.Trim();$ram=[math]::Round($os.TotalVisibleMemorySize/1MB,1)
$steps=@('Establishing secure channel',650),@('Verifying host fingerprint',550),@('Enabling 24-bit display engine',500),@('Loading service manifest',600)
Out ((At $bx ($by+7))+(Bar 0 46 $BCo))
for($i=0;$i -lt $steps.Count;$i++){Step $bx ($by+2+$i) $steps[$i][0] $steps[$i][1];BootBar $bx ($by+7) ($i/$steps.Count) (($i+1)/$steps.Count)}
Z 350
for($y=$by+7;$y -ge $by;$y--){Out ((At 0 $y)+"$E[2K");Z 22}

# ================= 2. Build logo =================
Phase 2 'BUILD'
$top=[math]::Max(3,[int](($h-30)/3)+2)
$L1=Logo 'NAKNUT' $top;$L2=Logo 'SERVICE' ($top+7);$Ls=@($L1,$L2)
Build $Ls;Chime 523,659,784,1047
ShineType $Ls 'Professional Windows Setup & Installation' ($top+14)

# ================= 3. System profile (rows type in parallel) =================
Phase 3 'PROFILE'
$cy=$top+16;$cw=62;$cx=Mid $cw;$title='SYSTEM PROFILE'
$rows=@(@('HOST',$env:COMPUTERNAME),@('USER',$env:USERNAME),@('OS',$os.Caption),@('CPU',$cpu),@('MEMORY',"$ram GB"),@('SHELL',"PowerShell $($PSVersionTable.PSVersion)"),@('DISPLAY',"$w x $h  /  24-bit color"))
$nR=$rows.Count;$vals=$rows|ForEach-Object{$v=[string]$_[1];if($v.Length -gt $cw-15){$v.Substring(0,$cw-18)+'...'}else{$v}}
$topS="$([char]0x256D)$HZ $title "+($HZ*($cw-5-$title.Length))+"$([char]0x256E)";$botS="$([char]0x2570)"+($HZ*($cw-2))+"$([char]0x256F)"
$f=0;$pt=0;do{$o='';$done=$true
  $nt=[math]::Min($cw,($f+1)*6);for($i=$pt;$i -lt $nt;$i++){$c=Fg (Grad ($i/($cw-1)));$o+=(At ($cx+$i) $cy)+$c+$topS[$i]+(At ($cx+$i) ($cy+$nR+1))+$c+$botS[$i]};$pt=$nt;if($nt -lt $cw){$done=$false}
  for($i=0;$i -lt $nR;$i++){$y=$cy+1+$i
    if($f -eq $i){$o+=(At $cx $y)+(Fg (Grad 0))+$VT+(At ($cx+$cw-1) $y)+(Fg (Grad 1))+$VT+(At ($cx+3) $y)+(Fg $MUT)+$rows[$i][0].PadRight(9)}
    $v=$vals[$i];$a=($f-$i-2)*3
    if($a -ge 0 -and $a -lt $v.Length){$o+=(At ($cx+12+$a) $y)+(Fg $TXT)+$v.Substring($a,[math]::Min(3,$v.Length-$a))}
    if($a+3 -lt $v.Length){$done=$false}}
  Out $o;$f++;Z 30}while(-not $done)
Z 1300
Out ((At 0 $cy)+"$E[J")
Out ((At 1 ($h-2))+(Fg $DIM)+$sid+(At ($w-2-$hint.Length) ($h-2))+$hint)

# ================= 4. Parallel install =================
Phase 4 'INSTALL'
$mods='Core modules','Display engine','Color palette','Service profile','Naknut toolkit'
$nm=$mods.Count;$pv=@(0.0)*$nm;$spd=0..($nm-1)|ForEach-Object{1.2+$rnd.NextDouble()*1.6};$px=Mid 53
$f=0;do{$o='';$all=$true;$sum=0;$dn=0
  for($i=0;$i -lt $nm;$i++){if($f -ge $i*4 -and $pv[$i] -lt 100){$pv[$i]=[math]::Min(100,$pv[$i]+$spd[$i]*(0.5+$rnd.NextDouble()))}
    if($pv[$i] -lt 100){$all=$false;$ic=(Fg $S0)+$SP[($f+$i)%10];$tc=$MUT}else{$dn++;$ic=(Fg $OK)+$CHK;$tc=$TXT}
    $o+=(At $px ($cy+3+$i))+$ic+'  '+(Fg $tc)+$mods[$i].PadRight(19)+(Bar ($pv[$i]/100) 22 $BCm)+(Fg $TXT)+('{0,5:0}%' -f $pv[$i]);$sum+=$pv[$i]}
  $o+=(At $px $cy)+(Fg $S0)+$SP[$f%10]+'  '+(Fg $TXT)+'Installing  '+(Fg $MUT)+("$dn of $nm modules").PadRight(16)
  $o+=(At $px ($cy+1))+(Bar ($sum/(100*$nm)) 46 $BCo)+(Fg $TXT)+('{0,5:0}%' -f ($sum/$nm))
  Out $o;$f++;Z 25}while(-not $all)
Out ((At $px $cy)+(Fg $OK)+$CHK+'  '+(Fg $TXT)+'All modules ready'.PadRight(40))
Z 600
Out ((At 0 $cy)+"$E[J")

# ================= 5. Finale: glow pulse + sparkles =================
Phase 5 'ONLINE';$script:scan=$false
Out ((At 1 ($h-1))+(Fg (Mix $TRK $S1 .5))+($HZ*($w-2))+(At ($w-2-$hint.Length) ($h-2))+(' '*$hint.Length))
$sx0=[math]::Min($L1.X,$L2.X)-4;$sx1=[math]::Max($L1.X+$L1.W,$L2.X+$L2.W)+4;$spk=@()
foreach($g in .25,.5,.75,.5,.25,0,.35,.7,.35,0,0,0){
  $o='';foreach($p in $spk){$o+=(At $p[0] $p[1])+' '};Out $o;Draw $L1 $g;Draw $L2 $g
  $spk=@();$o='';for($j=0;$j -lt 16;$j++){$x=$rnd.Next($sx0,$sx1);$y=$rnd.Next($top-1,$top+14);if(IsGlyph $x $y){continue}
    $spk+=,@($x,$y);$o+=(At $x $y)+(Fg (Mix (Grad (($x-$sx0)/($sx1-$sx0))) $WH ($rnd.NextDouble()*.6)))+'+*.'[$rnd.Next(3)]}
  Out $o;Z 35}
$o='';foreach($p in $spk){$o+=(At $p[0] $p[1])+' '};Out $o
$pill="   $DOT  ONLINE   "
Out ((At (Mid $pill.Length) $cy)+"$E[48;2;22;163;74m$E[38;2;240;253;244m"+$pill+"$E[0m")
Chime 784,1047,1319
$msg='Naknut Service is ready.';TypeG (Mid $msg.Length) ($cy+2) $msg 22
$demo='Demo only - nothing was installed or changed.';Out ((At (Mid $demo.Length) ($cy+3))+(Fg $DIM)+$demo)
try{[Console]::CursorVisible=$true}catch{}
for($i=9;$i -ge 0;$i--){$c="Press any key to exit ($i)";Out ((At 0 ($cy+5))+"$E[2K"+(At (Mid $c.Length) ($cy+5))+(Fg $DIM)+$c)
  for($j=0;$j -lt 10;$j++){if([Console]::KeyAvailable){$null=[Console]::ReadKey($true);$i=-1;break};Start-Sleep -m 100;Hud}}
Out ("$E[0m"+(At 0 ($cy+7)))
[Console]::OutputEncoding=$oe
