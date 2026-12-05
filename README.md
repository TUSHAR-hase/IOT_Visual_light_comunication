# VLC Receiver

Read ESP32 LED messages with the back camera of an Android phone. The receiver can track the blue halo of a bright LED when reflections obscure its OFF gaps. It also reads bright-area changes and local contrast for other LED setups. Each detector checks the packet length and CRC before adding a message to history.

## Run the project

1. For a discrete LED, connect GPIO 4 through a 220–330 Ω resistor to its anode and connect the cathode to GND. Open [the ESP32 sketch](esp32_vlc_transmitter/esp32_vlc_transmitter.ino) in Arduino IDE, select your ESP32 board and port, then upload. The default message is `IOT`. Edit `TEST_WORD` to send 1–64 UTF-8 bytes.
2. Install the Android APK, or connect the phone with USB debugging and run `flutter run` from this project. The receiver screen is titled **Live Detection**.
3. Tap **Open receiver** and allow camera access. Aim the smaller circle at the LED. The larger circle allows movement when the LED has a bright core. Press **EN** on the ESP32 once the camera is ready. The sketch repeats automatically.
4. A clean `IOT` transmission takes **13.25 seconds** from START to END and uses **26 LED pulses**, including the framing and CRC. If the app is opened mid-packet, it waits for the next START. The original unframed sketch and legacy pin-13 demo require updating the transmitter.

The live screen shows the latest measured blink or data interval, accepted START count, current packet progress, and rejection count. **Blinks seen** counts everything seen during the scan, including repeated attempts. If no START is accepted, aim at the LED and press **EN** to restart the sketch from START. **Rescan** resets signal calibration without restarting the camera. The restart icon reopens the camera if the frame stream stalls. The **Minimum LED contrast** setting applies to the small-spot detector.

### Measure packet delivery at a distance

1. To send an exact batch, set `PACKET_LIMIT` to `10` in the sketch and upload it. The default `0` repeats continuously. Keep `REPEAT_TRANSMISSION` enabled for a batch.
2. At each distance, open the live receiver, tap **Start test** in **Packet Delivery Test**, then press **EN** on the ESP32. The app counts verified packets for this run.
3. After the last packet ends, tap **Stop test**, enter **Total packets sent** from the ESP32 Serial Monitor and tap **Apply**. The phone can miss an entire packet, so use the transmitter's total for the denominator.
4. Record the delivery rate and tap **Start test** at the next distance. For example, 8 verified out of 10 sent gives 80%.

## Wire format

The ESP32 sends one **850 ms ON** START blink after the LED has been OFF for the repeat pause. The receiver can acquire the blink after observing at least 380 ms OFF. After START, the LED stays OFF for **220 ms**. The frame carries a one-byte length, UTF-8 payload, and CRC-16/CCITT-FALSE, high byte first. CRC covers the length and payload (initial `FFFF`, polynomial `1021`, no reflection or final XOR). The `IOT` frame bytes are `03 49 4F 54 9B A3`.

Every data pulse is **160 ms ON**. The interval from the start of that pulse to the start of the next carries two bits. The most significant pair comes first.

| Bits | Interval between pulses |
| --- | --- |
| `00` | 445 ms |
| `01` | 320 ms |
| `10` | 570 ms |
| `11` | 695 ms |

The **500 ms ON** END blink closes the final data interval. When END falls, the receiver validates the declared length and CRC before displaying the text. The ESP32 waits **950 ms OFF** before repeating.

The receiver also supports the previous framed sketches. For the two-blink START, it matches both long blinks across a wider gap so the older 500 ms target does not keep the receiver stuck waiting on an otherwise usable pair.

Set `REPEAT_TRANSMISSION` to `false` to send once. The Serial Monitor at 115200 baud prints START with the message and CRC, then END after the LED turns off.

## Tests

Run `flutter test` for the optical detector, packet framing, CRC rejection and recovery after dropped frames. The app also retains an optional custom TFLite mode in Settings. Its supported input and output shapes are in [the model notes](assets/models/README.md).
