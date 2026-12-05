// External LED: GPIO 4 -> 220–330 ohm resistor -> LED anode; cathode -> GND.
#include <Arduino.h>

constexpr uint8_t LED_PIN = 4;
// START: 850 ms ON after the repeat pause, then 220 ms OFF.
// DATA: 160 ms ON per symbol. Time from this pulse to the next gives two bits.
// END: 500 ms ON. Its leading edge closes the last data interval.
constexpr unsigned START_ON_MS = 850;
constexpr unsigned START_OFF_MS = 220;
constexpr unsigned DATA_ON_MS = 160;
constexpr unsigned END_ON_MS = 500;
constexpr unsigned SYMBOL_INTERVAL_MS[] = {445, 320, 570, 695};  // 00, 01, 10, 11
constexpr unsigned REPEAT_PAUSE_MS = 950;
constexpr bool REPEAT_TRANSMISSION = true;
constexpr unsigned long PACKET_LIMIT = 0;  // 0 repeats continuously; 10 sends a test batch.
constexpr char TEST_WORD[] = "IOT";  // 1–64 UTF-8 bytes.
constexpr size_t PAYLOAD_SIZE = sizeof(TEST_WORD) - 1;
static_assert(PAYLOAD_SIZE >= 1 && PAYLOAD_SIZE <= 64, "Use 1 to 64 payload bytes");

void sendPulse(unsigned durationMs, unsigned gapMs) {
  digitalWrite(LED_PIN, HIGH);
  delay(durationMs);
  digitalWrite(LED_PIN, LOW);
  if (gapMs > 0) delay(gapMs);
}

void sendByte(uint8_t value) {
  // Send four two-bit symbols, most significant pair first.
  for (int shift = 6; shift >= 0; shift -= 2) {
    const unsigned symbol = (value >> shift) & 0x03;
    sendPulse(DATA_ON_MS, SYMBOL_INTERVAL_MS[symbol] - DATA_ON_MS);
  }
}

// CRC-16/CCITT-FALSE: init FFFF, polynomial 1021, MSB first, no final XOR.
uint16_t updateCrc(uint16_t crc, uint8_t value) {
  crc ^= static_cast<uint16_t>(value) << 8;
  for (int bit = 0; bit < 8; ++bit) {
    crc = (crc & 0x8000) ? (crc << 1) ^ 0x1021 : crc << 1;
  }
  return crc;
}

void transmitWord() {
  uint16_t crc = updateCrc(0xffff, PAYLOAD_SIZE);
  for (size_t i = 0; i < PAYLOAD_SIZE; ++i) {
    crc = updateCrc(crc, static_cast<uint8_t>(TEST_WORD[i]));
  }
  Serial.printf("START v4: %s (%u bytes, %u pulses, CRC %04X)\n", TEST_WORD,
                static_cast<unsigned>(PAYLOAD_SIZE),
                static_cast<unsigned>((PAYLOAD_SIZE + 3) * 4 + 2),
                static_cast<unsigned>(crc));
  sendPulse(START_ON_MS, START_OFF_MS);
  sendByte(PAYLOAD_SIZE);
  for (size_t i = 0; i < PAYLOAD_SIZE; ++i) {
    sendByte(static_cast<uint8_t>(TEST_WORD[i]));
  }
  sendByte(crc >> 8);
  sendByte(crc & 0xff);
  sendPulse(END_ON_MS, 0);
  Serial.println("END v4: LED off");
}

void setup() {
  pinMode(LED_PIN, OUTPUT);
  digitalWrite(LED_PIN, LOW);
  Serial.begin(115200);
  delay(1500);  // Give the camera an OFF reference before the first START.
}

void loop() {
  static unsigned long sent = 0;
  if ((sent > 0 && !REPEAT_TRANSMISSION) ||
      (PACKET_LIMIT > 0 && sent >= PACKET_LIMIT)) {
    delay(100);
    return;
  }

  transmitWord();
  Serial.printf("Total packets sent: %lu\n", ++sent);
  delay(REPEAT_PAUSE_MS);
}
