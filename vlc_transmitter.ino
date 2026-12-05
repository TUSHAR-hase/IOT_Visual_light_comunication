// Legacy pin-13 OOK demo. The mobile receiver uses esp32_vlc_transmitter/esp32_vlc_transmitter.ino.
// Visual Light Communication (VLC) Transmitter
// Connect an LED with a resistor to digital pin 13 (or use onboard LED).

const int LED_PIN = 13;
const int BIT_DURATION_MS = 100; // Must match the bit duration in the Android app

void setup() {
  pinMode(LED_PIN, OUTPUT);
  digitalWrite(LED_PIN, LOW);
  delay(1000);
}

void sendPreamble() {
  // 5 ON/OFF blinks so the receiver synchronizes
  for (int i = 0; i < 5; i++) {
    digitalWrite(LED_PIN, HIGH);
    delay(BIT_DURATION_MS);
    digitalWrite(LED_PIN, LOW);
    delay(BIT_DURATION_MS);
  }
}

void sendByte(char c) {
  for (int i = 7; i >= 0; i--) {
    int bit = (c >> i) & 1;
    digitalWrite(LED_PIN, bit ? HIGH : LOW);
    delay(BIT_DURATION_MS);
  }
}

void sendStop() {
  digitalWrite(LED_PIN, LOW);
  delay(BIT_DURATION_MS * 3);
}

void transmitVlcMessage(const char* message) {
  sendPreamble();
  for (int i = 0; message[i] != '\0'; i++) {
    sendByte(message[i]);
  }
  sendStop();
}

void loop() {
  transmitVlcMessage("HELLO VLC");
  delay(4000); // Wait 4 seconds between transmissions
}

