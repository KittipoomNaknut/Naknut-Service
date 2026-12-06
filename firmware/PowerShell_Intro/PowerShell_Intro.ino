#include "USB.h"
#include "USBHIDKeyboard.h"

#define RGB_PIN    48   // DevKitC-1 v1.1 ใช้ 38
#define ARM_BUTTON 0    // ปุ่ม BOOT

USBHIDKeyboard Keyboard;

// บรรทัดแรก: ปิด PSReadLine + หน้า Loading + ซ่อนตัวอักษรที่กำลังพิมพ์
const char PS_PRE[] = R"PS(Remove-Module PSReadLine -ea 0;$u=$Host.UI.RawUI;$u.WindowTitle='Kittipoom Service';$u.BackgroundColor='Black';cls;Write-Host;Write-Host '   KITTIPOOM SERVICE  ::  loading modules, please wait...' -f Cyan;$u.ForegroundColor='Black')PS";

// ห้ามมี: backtick, tilde, Tab, บรรทัดว่าง
const char PS_SCRIPT[] = R"PS($ks={
$ui=$Host.UI.RawUI;$w=$ui.WindowSize.Width;$h=$ui.WindowSize.Height
try{[Console]::CursorVisible=$false}catch{}
$BK=[char]0x2588;$SH=[char]0x2591;$SD=[char]0x2592;$HL=[string][char]0x2550;$VL=[char]0x2551;$TL=[char]0x2554;$TR=[char]0x2557;$BL=[char]0x255A;$BR=[char]0x255D;$CR=[char]13
$rnd=New-Object Random;$z=if($w -ge 112){2}else{1}
$os=Get-CimInstance Win32_OperatingSystem;$cpu=(Get-CimInstance Win32_Processor|select -f 1).Name.Trim();$ram=[math]::Round($os.TotalVisibleMemorySize/1MB,1)
$F=@{K=17,18,28,18,17;I=31,4,4,4,31;T=31,4,4,4,4;P=30,17,30,16,16;O=14,17,17,17,14;M=17,27,21,17,17;S=15,16,14,1,30;E=31,16,30,16,31;R=30,17,30,18,17;V=17,17,17,10,4;C=15,16,16,16,15;A=14,17,31,17,17;D=30,17,17,17,30;Y=17,10,4,4,4}
function W($x,$y,$s,$c){[Console]::SetCursorPosition($x,$y);[Console]::ForegroundColor=$c;[Console]::Write($s)}
function C($s){(' '*[math]::Max(0,[int](($w-$s.Length)/2)))+$s}
function T($s,$c='Green',$d=10){$t=$s.TrimStart();Write-Host (' '*($s.Length-$t.Length)) -NoNewline;foreach($ch in $t.ToCharArray()){Write-Host $ch -NoNewline -f $c;Start-Sleep -m $d};Write-Host}
function Spin($m,$ms){$sp='|/-\';$e=(Get-Date).AddMilliseconds($ms);$i=0;while((Get-Date) -lt $e){[Console]::ForegroundColor='Cyan';[Console]::Write("$CR  [$($sp[$i%4])] $m");$i++;Start-Sleep -m 60};[Console]::ForegroundColor='Green';[Console]::WriteLine("$CR  [+] $m")}
function Box($ls){$bw=58;Write-Host (C ("$TL"+$HL*3+'[ SYSTEM PROFILE ]'+$HL*($bw-21)+"$TR")) -f Cyan;foreach($l in $ls){Write-Host (C ("$VL "+$l.PadRight($bw-2).Substring(0,$bw-2)+" $VL")) -f Cyan;Start-Sleep -m 70};Write-Host (C ("$BL"+$HL*$bw+"$BR")) -f Cyan}
function G($wd){$o=@();for($r=0;$r -lt 5;$r++){$s='';foreach($ch in $wd.ToCharArray()){$v=$F["$ch"][$r];for($c=4;$c -ge 0;$c--){$s+=$(if(($v -shr $c) -band 1){'1'*$z}else{'0'*$z})};$s+='0'*$z};$o+=$s};$o}
function Ban($wd,$y0,$cols){$g=G $wd;$gw=$g[0].Length;$x0=[int](($w-$gw)/2);$nz='#@%&$?!*+=01<>'
for($f=1;$f -le 10;$f++){for($r=0;$r -lt 5;$r++){$s='';foreach($q in $g[$r].ToCharArray()){$s+=$(if($q -eq '1'){if($rnd.Next(10) -lt $f){$BK}else{$nz[$rnd.Next(14)]}}else{' '})};W $x0 ($y0+$r) $s $cols[$r]};Start-Sleep -m 40}
for($r=0;$r -lt 5;$r++){for($c=0;$c -lt $gw;$c++){if($g[$r][$c] -eq '1'){$a=$r+1;$b=$c+1;if($a -ge 5 -or $b -ge $gw -or $g[$a][$b] -ne '1'){W ($x0+$b) ($y0+$a) $SD 'DarkGray'}}}}
for($c=0;$c -le $gw+3;$c+=2){for($r=0;$r -lt 5;$r++){foreach($d in 0,1){$e=$c+$d;if($e -lt $gw -and $g[$r][$e] -eq '1'){W ($x0+$e) ($y0+$r) $BK 'White'};$e-=4;if($e -ge 0 -and $e -lt $gw -and $g[$r][$e] -eq '1'){W ($x0+$e) ($y0+$r) $BK $cols[$r]}}};Start-Sleep -m 1}}
function Rain($sec){$cl=New-Object int[] $w;for($i=0;$i -lt $w;$i++){$cl[$i]=-$rnd.Next($h)};$mx='0123456789ABCDEF$#@%KITPOMSERVC';$L=$mx.Length;$en=(Get-Date).AddSeconds($sec)
while((Get-Date) -lt $en){for($i=0;$i -lt $w-1;$i+=2){$y=$cl[$i];foreach($pr in @(0,'White'),@(1,'Green'),@(5,'DarkGreen')){$a=$y-$pr[0];if($a -ge 0 -and $a -lt $h-1){W $i $a $mx[$rnd.Next($L)] $pr[1]}};$a=$y-10;if($a -ge 0 -and $a -lt $h-1){W $i $a ' ' 'Black'};$cl[$i]=$(if($a -ge $h){-$rnd.Next(15)}else{$y+1})}}}
$tt='Kittipoom Service';for($i=1;$i -le $tt.Length;$i++){$ui.WindowTitle='> '+$tt.Substring(0,$i)+'_';Start-Sleep -m 25}
Clear-Host;Rain 3;Clear-Host;Write-Host
T '  [*] Initializing Kittipoom Service ...' 'Green' 14
Spin 'Loading core engine' 700
Spin 'Reading system profile' 700
Spin 'Calibrating display matrix' 600
Write-Host
Box @("HOST    : $env:COMPUTERNAME","USER    : $env:USERNAME","OS      : $($os.Caption)","CPU     : $cpu","MEMORY  : $ram GB","SHELL   : PowerShell $($PSVersionTable.PSVersion)")
Start-Sleep -m 1500
Clear-Host;$bar=$HL*[math]::Min($w-4,110);$bx=[int](($w-$bar.Length)/2)
W $bx 1 $bar 'DarkGray'
Ban 'KITTIPOOM' 3 @('White','Cyan','Cyan','DarkCyan','DarkCyan')
try{[Console]::Beep(523,70);[Console]::Beep(659,70);[Console]::Beep(784,70);[Console]::Beep(1047,160)}catch{}
Ban 'SERVICE' 10 @('White','Magenta','Magenta','DarkMagenta','DarkMagenta')
W $bx 17 $bar 'DarkGray'
[Console]::SetCursorPosition(0,19)
T (C '>> Professional Windows Setup & Installation <<') 'Yellow' 12
Write-Host
$mods=@('Core modules','Cyan'),@('Display engine','Blue'),@('Color palette','Magenta'),@('Service profile','Yellow'),@('Kittipoom toolkit','Green')
foreach($md in $mods){for($p=0;$p -le 100;$p+=4){$n=$p/4;Write-Host ("$CR  "+'|/-\'[$n%4]+" {0,-18} {1} {2,3}%" -f $md[0],(("$BK"*$n)+("$SH"*(25-$n))),$p) -NoNewline -f $md[1];Start-Sleep -m (10+$rnd.Next(30))};Write-Host ("$CR  + {0,-18} {1} DONE" -f $md[0],("$BK"*25)) -f Green}
Start-Sleep -m 600;Clear-Host;$ry=[math]::Max(1,[int]($h/2)-6)
Ban 'READY' $ry @('White','Green','Green','DarkGreen','DarkGreen')
try{[Console]::Beep(784,90);[Console]::Beep(1047,90);[Console]::Beep(1319,220)}catch{}
[Console]::SetCursorPosition(0,$ry+8)
T (C 'Kittipoom Service is online.') 'Green' 20
Write-Host (C 'Demo only - nothing was installed or changed.') -f DarkGray;Write-Host
try{[Console]::CursorVisible=$true}catch{}
for($i=9;$i -ge 0;$i--){Write-Host ("$CR"+(C "Press any key to exit ($i)")) -NoNewline -f DarkGray;for($j=0;$j -lt 10;$j++){if([Console]::KeyAvailable){$i=-1;break};Start-Sleep -m 100}}
}
cls;&$ks;exit
)PS";

void setColor(uint8_t r, uint8_t g, uint8_t b) {
  rgbLedWrite(RGB_PIN, r / 6, g / 6, b / 6);
}

void typeText(const char* s, uint16_t lineDelay) {
  for (const char* p = s; *p; p++) {
    if (*p == '\r') continue;
    if (*p == '\n') { Keyboard.write(KEY_RETURN); delay(lineDelay); }
    else Keyboard.write(*p);
  }
}

void runDemo() {
  setColor(255, 120, 0);                 // ORANGE: เปิด PowerShell
  Keyboard.press(KEY_LEFT_GUI); Keyboard.press('r');
  delay(50); Keyboard.releaseAll();
  delay(800);
  Keyboard.println("powershell");
  delay(2500);

  Keyboard.press(KEY_LEFT_GUI); Keyboard.press(KEY_UP_ARROW);   // maximize
  delay(50); Keyboard.releaseAll();
  delay(700);

  setColor(150, 0, 255);                 // PURPLE: กำลังพิมพ์
  typeText(PS_PRE, 0);
  Keyboard.write(KEY_RETURN);
  delay(500);                            // รอ Remove-Module ทำงาน
  typeText(PS_SCRIPT, 5);

  setColor(0, 255, 0);                   // GREEN: เริ่มการแสดง
}

void setup() {
  pinMode(ARM_BUTTON, INPUT_PULLUP);
  setColor(0, 0, 255);
  Keyboard.begin();
  USB.begin();
  delay(2000);
  setColor(255, 255, 255);               // WHITE: armed
}

void loop() {
  static bool done = false;
  if (!done && digitalRead(ARM_BUTTON) == LOW) {
    delay(30);
    if (digitalRead(ARM_BUTTON) == LOW) { runDemo(); done = true; }
  }
}