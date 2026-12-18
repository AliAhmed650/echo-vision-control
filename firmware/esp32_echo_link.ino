// Echo Vision - test firmware for ESP32 (Arduino IDE, built-in BLE library).
// Purpose: verify the app <-> device link BEFORE the camera/mic code exists.
//  - Advertises as "EchoVision-Brooch" (Nordic UART service).
//  - Sends a "status" message every 5 s.
//  - Serial Monitor (115200, newline): "s 4" sends sign #4, "p مرحبا ازيك" sends speech.
//  - Prints every command received from the app.
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>

#define SVC_UUID "6e400001-b5a3-f393-e0a9-e50e24dcca9e"
#define RX_UUID  "6e400002-b5a3-f393-e0a9-e50e24dcca9e"
#define TX_UUID  "6e400003-b5a3-f393-e0a9-e50e24dcca9e"

BLECharacteristic *txChar;
bool connected = false;
String inbuf;
int batt = 100;

void sendLine(String s) {
  if (!connected) return;
  s += "\n";
  for (size_t i = 0; i < s.length(); i += 20) {
    size_t n = min((size_t)20, s.length() - i);
    txChar->setValue((uint8_t *)s.c_str() + i, n);
    txChar->notify();
    delay(8);
  }
}

class ServerCb : public BLEServerCallbacks {
  void onConnect(BLEServer *) { connected = true; Serial.println("app connected"); }
  void onDisconnect(BLEServer *s) { connected = false; Serial.println("app disconnected"); s->getAdvertising()->start(); }
};

class RxCb : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *c) {
    inbuf += String(c->getValue().c_str());
    int nl;
    while ((nl = inbuf.indexOf('\n')) >= 0) {
      Serial.println("<- " + inbuf.substring(0, nl));
      inbuf.remove(0, nl + 1);
    }
  }
};

void setup() {
  Serial.begin(115200);
  BLEDevice::init("EchoVision-Brooch");
  BLEServer *server = BLEDevice::createServer();
  server->setCallbacks(new ServerCb());
  BLEService *svc = server->createService(SVC_UUID);
  txChar = svc->createCharacteristic(TX_UUID, BLECharacteristic::PROPERTY_NOTIFY);
  txChar->addDescriptor(new BLE2902());
  BLECharacteristic *rx = svc->createCharacteristic(RX_UUID, BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  rx->setCallbacks(new RxCb());
  svc->start();
  BLEAdvertising *adv = BLEDevice::getAdvertising();
  adv->addServiceUUID(SVC_UUID);
  adv->start();
  Serial.println("advertising as EchoVision-Brooch");
}

unsigned long lastStatus = 0;

void loop() {
  if (millis() - lastStatus > 5000) {
    lastStatus = millis();
    if (batt > 5) batt--;
    sendLine("{\"t\":\"status\",\"batt\":" + String(batt) + ",\"sig\":4,\"fw\":\"0.1.0\"}");
  }
  if (Serial.available()) {
    String line = Serial.readStringUntil('\n');
    line.trim();
    if (line.startsWith("s ")) sendLine("{\"t\":\"sign\",\"i\":" + line.substring(2) + ",\"conf\":0.93,\"ms\":250}");
    if (line.startsWith("p ")) sendLine("{\"t\":\"speech\",\"text\":\"" + line.substring(2) + "\"}");
  }
}
