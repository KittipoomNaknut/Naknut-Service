# Kittipoom Service intro v2 - ESP32-S3 types one line, this file does the show.
# 24-bit color via VT sequences (Windows Terminal / Win10+ console). Press any key to skip animations.
# File is pure ASCII on purpose: every non-ASCII glyph is built from [char] codes.
$ui=$Host.UI.RawUI;$ui.BackgroundColor='Black';Clear-Host
$w=$ui.WindowSize.Width;$h=$ui.WindowSize.Height
$E=[char]27;$rnd=New-Object Random;$script:fast=$false
try{[Console]::CursorVisible=$false}catch{}

# ---- Font: ANSI Shadow, encoded  # = full block, = | a b c d = double-line box parts ----
$FONT=@{
K='##b  ##b','##| ##ad','#####ad ','##a=##b ','##|  ##b','c=d  c=d'
I='##b','##|','##|','##|','##|','c=d'
T='########b','c==##a==d','   ##|   ','   ##|   ','   ##|   ','   c=d   '
P='######b ','##a==##b','######ad','##a===d ','##|     ','c=d     '
O=' ######b ','##a===##b','##|   ##|','##|   ##|','c######ad',' c=====d '
M='###b   ###b','####b ####|','##a####a##|','##|c##ad##|','##| c=d ##|','c=d     c=d'
S='#######b','##a====d','#######b','c====##|','#######|','c======d'
E='#######b','##a====d','#####b  ','##a==d  ','#######b','c======d'
R='######b ','##a==##b','######ad','##a==##b','##|  ##|','c=d  c=d'
V='##b   ##b','##|   ##|','##|   ##|','c##b ##ad',' c####ad ','  c===d  '
C=' ######b','##a====d','##|     ','##|     ','c######b',' c=====d'
}
$MAP=@{'#'=[char]0x2588;'='=[char]0x2550;'|'=[char]0x2551;'a'=[char]0x2554;'b'=[char]0x2557;'c'=[char]0x255A;'d'=[char]0x255D}
function Glyphs($word){$o=@('','','','','','');foreach($ch in $word.ToCharArray()){$f=$FONT["$ch"];for($r=0;$r -lt 6;$r++){$o[$r]+=$f[$r]}};$o}

# ---- Fallback: no VT support or window too narrow -> plain banner ----
if(-not $Host.UI.SupportsVirtualTerminal -or $w -lt 72 -or $h -lt 28){
  foreach($wd in 'KITTIPOOM','SERVICE'){foreach($row in (Glyphs $wd)){foreach($k in $MAP.Keys){$row=$row.Replace([string]$k,[string]$MAP[$k])};Write-Host $row -f Cyan};Write-Host}
  Write-Host 'Kittipoom Service is ready.  (Demo only - nothing was installed or changed.)' -f Green
  try{[Console]::CursorVisible=$true}catch{}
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
# Sleep, unless a key was pressed: then the rest of the show runs without delays
function Z($ms){if($script:fast){return};if([Console]::KeyAvailable){$null=[Console]::ReadKey($true);$script:fast=$true;return};Start-Sleep -m $ms}
function Chime($notes){if($script:fast){return};try{foreach($f in $notes){[Console]::Beep($f,70)}}catch{}}

# ---- Logo rendering: shadow parts are a darker shade of the same gradient (3D look) ----
function Cell($ch,$t,$wt){if($ch -eq ' '){return ' '};$c=Grad $t;if($ch -ne '#'){$c=Mix $c $SHD .6};if($wt -gt 0){$c=Mix $c $WH $wt};(Fg $c)+$MAP["$ch"]}
function Logo($word,$y){$g=Glyphs $word;$gw=$g[0].Length;@{G=$g;W=$gw;X=[int](($w-$gw)/2);Y=$y}}
function Col($L,$x,$wt){$s='';$t=$x/($L.W-1);for($r=0;$r -lt 6;$r++){$s+=(At ($L.X+$x) ($L.Y+$r))+(Cell $L.G[$r][$x] $t $wt)};$s}
function Draw($L,$wt){$s='';for($x=0;$x -lt $L.W;$x++){$s+=Col $L $x $wt};Out $s}
# Left-to-right wipe with a white-hot leading edge that cools into the gradient
function Reveal($L){for($x=0;$x -lt $L.W+5;$x++){$s='';for($d=0;$d -le 4;$d++){$q=$x-$d;if($q -ge 0 -and $q -lt $L.W){$s+=Col $L $q (1-$d/4)}};Out $s;Z 6}}
# A soft light band sweeping across the letters
function Shine($L){for($c=-6;$c -lt $L.W+6;$c+=2){$s='';for($q=$c-6;$q -le $c+5;$q++){if($q -ge 0 -and $q -lt $L.W){$s+=Col $L $q ([math]::Max(0,1-[math]::Abs($q-$c)/5)*.85)}};Out $s;Z 10}}

# ---- Text helpers ----
function TypeAt($x,$y,$txt,$c,$ms){Out (At $x $y);foreach($ch in $txt.ToCharArray()){Out ((Fg $c)+$ch);Z $ms}}
function TypeG($x,$y,$txt,$ms){Out (At $x $y);$n=[math]::Max(1,$txt.Length-1);for($i=0;$i -lt $txt.Length;$i++){Out ((Fg (Grad ($i/$n)))+$txt[$i]);Z $ms}}
function GLine($x,$y,$str){$s=At $x $y;$n=[math]::Max(1,$str.Length-1);for($i=0;$i -lt $str.Length;$i++){$s+=(Fg (Grad ($i/$n)))+$str[$i]};Out $s}
$SP=0x280B,0x2819,0x2839,0x2838,0x283C,0x2834,0x2826,0x2827,0x2807,0x280F|ForEach-Object{[char]$_}
$CHK=[char]0x2713;$HZ=[string][char]0x2500;$VT=[char]0x2502;$DOT=[char]0x25CF
function Step($x,$y,$label,$ms){$t0=Get-Date;$i=0
  while(((Get-Date)-$t0).TotalMilliseconds -lt $ms -and -not $script:fast){Out ((At $x $y)+(Fg $S0)+$SP[$i%10]+'  '+(Fg $MUT)+$label);$i++;Z 70}
  Out ((At $x $y)+(Fg $OK)+$CHK+'  '+(Fg $TXT)+$label.PadRight(40)+(Fg $DIM)+('{0:0.00}s' -f ((Get-Date)-$t0).TotalSeconds))}

# ================= 1. Boot =================
$tt='Kittipoom Service';for($i=1;$i -le $tt.Length;$i++){$ui.WindowTitle=$tt.Substring(0,$i)+'_';Start-Sleep -m 20};$ui.WindowTitle=$tt
$bx=Mid 52;$by=[math]::Max(1,[int]($h/2)-4)
TypeAt $bx $by 'naknut-service' $TXT 25;Out ((Fg $DIM)+'  ::  secure session')
$os=Get-CimInstance Win32_OperatingSystem;$cpu=(Get-CimInstance Win32_Processor|Select-Object -First 1).Name.Trim();$ram=[math]::Round($os.TotalVisibleMemorySize/1MB,1)
Step $bx ($by+2) 'Establishing secure channel' 650
Step $bx ($by+3) 'Verifying host fingerprint' 550
Step $bx ($by+4) 'Enabling 24-bit display engine' 500
Step $bx ($by+5) 'Loading service manifest' 600
Z 450
for($y=$by+5;$y -ge $by;$y--){Out ((At 0 $y)+"$E[2K");Z 30}

# ================= 2. Logo =================
$top=[math]::Max(1,[int](($h-31)/3))
$L1=Logo 'KITTIPOOM' $top
$L2=Logo 'SERVICE' ($top+7)
Reveal $L1;Chime 523,659
Reveal $L2;Chime 784,1047
Shine $L1;Shine $L2
$tag='Professional Windows Setup & Installation'
TypeG (Mid $tag.Length) ($top+14) $tag 14

# ================= 3. System profile card =================
$cy=$top+16;$cw=62;$cx=Mid $cw;$title='SYSTEM PROFILE'
$rows=@(@('HOST',$env:COMPUTERNAME),@('USER',$env:USERNAME),@('OS',$os.Caption),@('CPU',$cpu),@('MEMORY',"$ram GB"),@('SHELL',"PowerShell $($PSVersionTable.PSVersion)"),@('DISPLAY',"$w x $h  /  24-bit color"))
GLine $cx $cy ("$([char]0x256D)$HZ $title "+($HZ*($cw-5-$title.Length))+"$([char]0x256E)");Z 40
for($i=0;$i -lt $rows.Count;$i++){Out ((At $cx ($cy+1+$i))+(Fg (Grad 0))+$VT+(At ($cx+$cw-1) ($cy+1+$i))+(Fg (Grad 1))+$VT);Z 25}
GLine $cx ($cy+1+$rows.Count) ("$([char]0x2570)"+($HZ*($cw-2))+"$([char]0x256F)")
for($i=0;$i -lt $rows.Count;$i++){$v=[string]$rows[$i][1];if($v.Length -gt $cw-15){$v=$v.Substring(0,$cw-18)+'...'}
  Out ((At ($cx+3) ($cy+1+$i))+(Fg $MUT)+$rows[$i][0].PadRight(9));TypeAt ($cx+12) ($cy+1+$i) $v $TXT 6}
Z 1400
Out ((At 0 $cy)+"$E[J")

# ================= 4. Smooth progress =================
$mods='Core modules','Display engine','Color palette','Service profile','Kittipoom toolkit'
$bw=46;$px=Mid ($bw+7)
$P8=0x258F,0x258E,0x258D,0x258C,0x258B,0x258A,0x2589|ForEach-Object{[char]$_};$FB=[char]0x2588
$BC=0..($bw-1)|ForEach-Object{Fg (Grad ($_/($bw-1)))};$TK=Fg $TRK
function Bar($y,$frac){$tot=[int]($frac*$bw*8);$full=[math]::Floor($tot/8);$part=$tot%8;$s=At $px $y
  for($i=0;$i -lt $bw;$i++){if($i -lt $full){$s+=$BC[$i]+$FB}elseif($i -eq $full -and $part -gt 0){$s+=$BC[$i]+$P8[$part-1]}else{$s+=$TK+$HZ}}
  Out ($s+(Fg $TXT)+('{0,5:0}%' -f ($frac*100)))}
$k=0
for($m=0;$m -lt $mods.Count;$m++){
  for($p=0;$p -le 100;$p+=4){
    Out ((At $px $cy)+"$E[2K"+(Fg $S0)+$SP[$k%10]+'  '+(Fg $TXT)+'Installing  '+(Fg $MUT)+$mods[$m]);$k++
    Bar ($cy+1) (($m*100+$p)/(100*$mods.Count));Z (8+$rnd.Next(18))}
  Out ((At ($px+2) ($cy+3+$m))+(Fg $OK)+$CHK+'  '+(Fg $TXT)+$mods[$m].PadRight(24)+(Fg $DIM)+'ready')}
Out ((At $px $cy)+"$E[2K"+(Fg $OK)+$CHK+'  '+(Fg $TXT)+'All modules ready')
Z 700
Out ((At 0 $cy)+"$E[J")

# ================= 5. Finale =================
foreach($g in .25,.5,.75,.5,.25,0,.35,.7,.35,0){Draw $L1 $g;Draw $L2 $g;Z 30}
$pill="   $DOT  ONLINE   "
Out ((At (Mid $pill.Length) $cy)+"$E[48;2;22;163;74m$E[38;2;240;253;244m"+$pill+"$E[0m")
Chime 784,1047,1319
$msg='Kittipoom Service is ready.';TypeG (Mid $msg.Length) ($cy+2) $msg 22
$demo='Demo only - nothing was installed or changed.';Out ((At (Mid $demo.Length) ($cy+3))+(Fg $DIM)+$demo)
try{[Console]::CursorVisible=$true}catch{}
for($i=9;$i -ge 0;$i--){$c="Press any key to exit ($i)";Out ((At 0 ($cy+5))+"$E[2K"+(At (Mid $c.Length) ($cy+5))+(Fg $DIM)+$c)
  for($j=0;$j -lt 10;$j++){if([Console]::KeyAvailable){$null=[Console]::ReadKey($true);$i=-1;break};Start-Sleep -m 100}}
Out ("$E[0m"+(At 0 ($cy+7)))
