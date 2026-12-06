// Naknut Service launcher: press BOOT -> open PowerShell -> type one line that runs scripts/intro.ps1.
#include "USB.h"
#include "USBHIDKeyboard.h"

constexpr uint8_t RGB_PIN = 48;    // DevKitC-1 v1.1: 38
constexpr uint8_t ARM_BUTTON = 0;  // BOOT button

#define SCRIPT_URL "https://raw.githubusercontent.com/KittipoomNaknut/Naknut-Service/main/scripts/intro.ps1"

// Typed into an open PowerShell window: passed through Win+R it gets blocked by AV/policy on some PCs.
// raw.githubusercontent.com caches ~5 min and ignores query strings, so a push shows up after that.
const char PS_LINE[] = "[Net.ServicePointManager]::SecurityProtocol='Tls12';irm '" SCRIPT_URL "'|iex";

struct Rgb { uint8_t r, g, b; };
constexpr Rgb BOOTING{0, 0, 255}, ARMED{255, 255, 255}, OPENING{255, 120, 0}, TYPING{150, 0, 255}, DONE{0, 255, 0};

USBHIDKeyboard Keyboard;

void led(Rgb c) { rgbLedWrite(RGB_PIN, c.r / 6, c.g / 6, c.b / 6); }

void combo(uint8_t mod, uint8_t key) {
  Keyboard.press(mod);
  Keyboard.press(key);
  delay(50);
  Keyboard.releaseAll();
}

bool armPressed() {
  if (digitalRead(ARM_BUTTON) != LOW) return false;
  delay(30);  // debounce
  return digitalRead(ARM_BUTTON) == LOW;
}

void launch() {
  led(OPENING);
  combo(KEY_LEFT_GUI, 'r');
  delay(800);
  Keyboard.println("powershell");
  delay(2500);  // PowerShell window needs time to open
  combo(KEY_LEFT_GUI, KEY_UP_ARROW);  // maximize: the full show needs at least 80x28
  delay(700);

  led(TYPING);
  Keyboard.println(PS_LINE);
  led(DONE);
}

void setup() {
  pinMode(ARM_BUTTON, INPUT_PULLUP);
  led(BOOTING);
  Keyboard.begin();
  USB.begin();
  delay(2000);
  led(ARMED);
}

void loop() {
  static bool done = false;
  if (!done && armPressed()) {
    launch();
    done = true;
  }
}
