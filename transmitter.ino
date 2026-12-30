#include <esp_now.h>
#include <WiFi.h>

// --- INPUT PINS (All on ADC1 - safe alongside Wi-Fi/ESP-NOW) ---
#define JOY_X_PIN 34
#define JOY_Y_PIN 35
#define POT4_PIN  32
#define POT5_PIN  33
#define POT6_PIN  36  // Labeled VP on most boards

// REPLACE THIS with your ESP32-32E Receiver MAC Address
uint8_t receiverAddress[] = {0xF4, 0x65, 0x0B, 0xB5, 0x82, 0x08};

// --- DATA PACKET (Must match receiver exactly) ---
typedef struct struct_message {
  int angle1;
  int angle2;
  int angle3;
  int angle4;
  int angle5;
  int angle6;
} struct_message;

// Start joystick-controlled angles at 90°
struct_message outgoingAngles = {90, 90, 90, 90, 90, 50};
esp_now_peer_info_t peerInfo = {};

// --- SETTINGS ---
const int SAMPLES = 5;
const int JOY_DEADZONE = 150;
const int MAX_STEP = 3; // Max degrees added/subtracted per loop

// Global calibration variables (accessible by both setup and loop)
int centerJoyX = 2048;
int centerJoyY = 2048;

int readSmoothed(int pin) {
  long sum = 0;
  for (int i = 0; i < SAMPLES; i++) {
    sum += analogRead(pin);
    delay(1);
  }
  return sum / SAMPLES;
}

void setup() {
  Serial.begin(115200);
  delay(500);

  Serial.println("\n--- Starting ESP-NOW Controller ---");
  WiFi.mode(WIFI_STA);

  if (esp_now_init() != ESP_OK) {
    Serial.println("ERROR: Failed to initialize ESP-NOW");
    return;
  }

  memcpy(peerInfo.peer_addr, receiverAddress, 6);
  peerInfo.channel = 0;
  peerInfo.encrypt = false;

  if (esp_now_add_peer(&peerInfo) != ESP_OK) {
    Serial.println("ERROR: Failed to add receiver peer");
    return;
  }

  Serial.println("Calibrating joystick center... DO NOT TOUCH");
  delay(300);
  long sumX = 0, sumY = 0;
  for (int i = 0; i < 50; i++) {
    sumX += analogRead(JOY_X_PIN);
    sumY += analogRead(JOY_Y_PIN);
    delay(5);
  }
  centerJoyX = sumX / 50;
  centerJoyY = sumY / 50;
  Serial.printf("Calibrated Center -> X: %d | Y: %d\n", centerJoyX, centerJoyY);

  Serial.println("--- Setup Complete: Transmitting Angles ---\n");
}

void loop() {
  // 1. Read analog values
  int rawJoyX = readSmoothed(JOY_X_PIN);
  int rawJoyY = readSmoothed(JOY_Y_PIN);
  int rawPot4 = readSmoothed(POT4_PIN);
  int rawPot5 = readSmoothed(POT5_PIN);
  int rawPot6 = readSmoothed(POT6_PIN);

  // 2. Apply deadzone around calibrated resting center
  int diffX = rawJoyX - centerJoyX;
  int diffY = rawJoyY - centerJoyY;

  int stepX = 0;
  int stepY = 0;

  if (abs(diffX) > JOY_DEADZONE) {
    if (diffX > 0) {
      stepX = map(rawJoyX, centerJoyX + JOY_DEADZONE, 4095, 1, MAX_STEP);
    } else {
      stepX = map(rawJoyX, 0, centerJoyX - JOY_DEADZONE, -MAX_STEP, -1);
    }
  }

  if (abs(diffY) > JOY_DEADZONE) {
    if (diffY > 0) {
      stepY = map(rawJoyY, centerJoyY + JOY_DEADZONE, 4095, 1, MAX_STEP);
    } else {
      stepY = map(rawJoyY, 0, centerJoyY - JOY_DEADZONE, -MAX_STEP, -1);
    }
  }

  // 3. Update joystick angles and mirror angle3
  outgoingAngles.angle1 = constrain(outgoingAngles.angle1 + stepX, 0, 180);
  outgoingAngles.angle2 = constrain(outgoingAngles.angle2 + stepY, 0, 180);
  outgoingAngles.angle3 = 180 - outgoingAngles.angle2;

  // 4. Potentiometers remain direct absolute mapping
  outgoingAngles.angle4 = map(rawPot4, 0, 4095, 0, 180);
  outgoingAngles.angle5 = map(rawPot5, 0, 4095, 45, 135);
  outgoingAngles.angle6 = map(rawPot6, 0, 4095, 0, 105);

  // 5. Send packet via ESP-NOW
  esp_now_send(receiverAddress, (uint8_t *) &outgoingAngles, sizeof(outgoingAngles));

  delay(15);
}
