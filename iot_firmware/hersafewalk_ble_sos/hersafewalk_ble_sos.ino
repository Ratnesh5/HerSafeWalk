/*
 * HerSafeWalk - ESP32 BLE Safety Wearable Firmware
 * ------------------------------------------------
 * Hardware:
 *  - ESP32 DevKit v1 (or ESP32-C3 / ESP32-S3)
 *  - Push Button (Panic SOS): GPIO 14 -> GND (INPUT_PULLUP)
 *  - Tilt / Vibration Sensor (Optional Fall/Shake): GPIO 27 -> GND (INPUT_PULLUP)
 *  - Active Buzzer (+): GPIO 25 -> GND
 *  - Status LED: GPIO 2 (onboard LED)
 *  - Battery Sense (Optional voltage divider): GPIO 34
 */

#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>

#define SERVICE_UUID        "4fafc201-1fb5-459e-8fcc-c5c9c331914b"
#define SOS_CHAR_UUID       "beb5483e-36e1-4688-b7f5-ea07361b26a8"
#define BATTERY_CHAR_UUID   "beb5483e-36e1-4688-b7f5-ea07361b26a9"
#define COMMAND_CHAR_UUID   "beb5483e-36e1-4688-b7f5-ea07361b26aa"

const int PIN_SOS_BUTTON = 14;
const int PIN_IMPACT_SENSOR = 27;
const int PIN_BUZZER = 25;
const int PIN_LED = 2;

BLEServer* pServer = nullptr;
BLECharacteristic* pSosChar = nullptr;
BLECharacteristic* pBatteryChar = nullptr;
BLECharacteristic* pCommandChar = nullptr;

bool deviceConnected = false;
bool buzzerActive = false;
unsigned long lastSosMillis = 0;
unsigned long lastBatteryMillis = 0;
const unsigned long SOS_DEBOUNCE_MS = 2500;
const unsigned long BATTERY_INTERVAL_MS = 15000;

class ServerCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer* server) override {
    deviceConnected = true;
    digitalWrite(PIN_LED, HIGH);
    Serial.println("HerSafeWalk App Connected");
  }

  void onDisconnect(BLEServer* server) override {
    deviceConnected = false;
    digitalWrite(PIN_LED, LOW);
    Serial.println("App Disconnected - Restarting advertising");
    BLEDevice::startAdvertising();
  }
};

class CommandCallbacks : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* characteristic) override {
    String cmd = characteristic->getValue().c_str();
    cmd.trim();
    cmd.toUpperCase();
    Serial.print("Received Command: ");
    Serial.println(cmd);

    if (cmd == "BUZZ_ON") {
      buzzerActive = true;
      digitalWrite(PIN_BUZZER, HIGH);
    } else if (cmd == "BUZZ_OFF") {
      buzzerActive = false;
      digitalWrite(PIN_BUZZER, LOW);
    } else if (cmd == "ACK") {
      // Short double-beep confirmation that the phone dispatched SOS
      for (int i = 0; i < 2; i++) {
        digitalWrite(PIN_BUZZER, HIGH);
        delay(120);
        digitalWrite(PIN_BUZZER, LOW);
        delay(100);
      }
    }
  }
};

void sendSosNotification(const char* payload) {
  unsigned long now = millis();
  if (now - lastSosMillis < SOS_DEBOUNCE_MS) return;
  lastSosMillis = now;

  Serial.print("Triggering SOS: ");
  Serial.println(payload);

  if (deviceConnected && pSosChar != nullptr) {
    pSosChar->setValue((uint8_t*)payload, strlen(payload));
    pSosChar->notify();
  }

  // Local audible/visual feedback
  digitalWrite(PIN_BUZZER, HIGH);
  delay(200);
  if (!buzzerActive) {
    digitalWrite(PIN_BUZZER, LOW);
  }
}

void setup() {
  Serial.begin(115200);

  pinMode(PIN_SOS_BUTTON, INPUT_PULLUP);
  pinMode(PIN_IMPACT_SENSOR, INPUT_PULLUP);
  pinMode(PIN_BUZZER, OUTPUT);
  pinMode(PIN_LED, OUTPUT);
  digitalWrite(PIN_BUZZER, LOW);
  digitalWrite(PIN_LED, LOW);

  BLEDevice::init("HerSafeWalk Band");
  pServer = BLEDevice::createServer();
  pServer->setCallbacks(new ServerCallbacks());

  BLEService* pService = pServer->createService(SERVICE_UUID);

  pSosChar = pService->createCharacteristic(
    SOS_CHAR_UUID,
    BLECharacteristic::PROPERTY_NOTIFY | BLECharacteristic::PROPERTY_READ
  );
  pSosChar->addDescriptor(new BLE2902());

  pBatteryChar = pService->createCharacteristic(
    BATTERY_CHAR_UUID,
    BLECharacteristic::PROPERTY_NOTIFY | BLECharacteristic::PROPERTY_READ
  );
  pBatteryChar->addDescriptor(new BLE2902());
  uint8_t initialBat = 95;
  pBatteryChar->setValue(&initialBat, 1);

  pCommandChar = pService->createCharacteristic(
    COMMAND_CHAR_UUID,
    BLECharacteristic::PROPERTY_WRITE
  );
  pCommandChar->setCallbacks(new CommandCallbacks());

  pService->start();

  BLEAdvertising* pAdvertising = BLEDevice::getAdvertising();
  pAdvertising->addServiceUUID(SERVICE_UUID);
  pAdvertising->setScanResponse(true);
  BLEDevice::startAdvertising();

  Serial.println("HerSafeWalk BLE Wearable Ready");
}

void loop() {
  // Active-LOW panic button
  if (digitalRead(PIN_SOS_BUTTON) == LOW) {
    sendSosNotification("SOS_BTN");
  }

  // Active-LOW tilt/vibration sensor
  if (digitalRead(PIN_IMPACT_SENSOR) == LOW) {
    sendSosNotification("SOS_FALL");
  }

  // Periodic battery update
  unsigned long now = millis();
  if (deviceConnected && (now - lastBatteryMillis >= BATTERY_INTERVAL_MS)) {
    lastBatteryMillis = now;
    uint8_t bat = 92; // Replace with ADC scaling if battery divider is wired
    pBatteryChar->setValue(&bat, 1);
    pBatteryChar->notify();
  }

  delay(50);
}
