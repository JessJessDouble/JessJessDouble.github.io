#include <esp_now.h>
#include <WiFi.h>
#include <ESP32Servo.h>

// --- SERVO OUTPUT PINS ---
#define SERVO1_PIN 18
#define SERVO2_PIN 19
#define SERVO3_PIN 21
#define SERVO4_PIN 22
#define SERVO5_PIN 23
#define SERVO6_PIN 25

Servo servo1, servo2, servo3, servo4, servo5, servo6;

// --- DATA PACKET (Must match transmitter exactly) ---
typedef struct struct_message {
  int angle1;
  int angle2;
  int angle3;
  int angle4;
  int angle5;
  int angle6;
} struct_message;

struct_message incomingAngles;

// --- ANTI-JITTER SETTINGS ---
// Smoothing factor (0.05 to 1.0): Lower = smoother & slower, Higher = faster & more responsive
const float SMOOTHING = 0.25; 
// Minimum degree change required before updating the servo (prevents 1-degree hum/buzz)
const int ANGLE_DEADBAND = 2;   

// Filtered float positions for smooth interpolation
float smooth1 = 90, smooth2 = 90, smooth3 = 90;
float smooth4 = 90, smooth5 = 90, smooth6 = 90;

// Last integer angle actually written to each servo
int lastSent1 = -1, lastSent2 = -1, lastSent3 = -1;
int lastSent4 = -1, lastSent5 = -1, lastSent6 = -1;

// Target angles updated safely by ESP-NOW callback
volatile int target1 = 90, target2 = 90, target3 = 90;
volatile int target4 = 90, target5 = 90, target6 = 90;
volatile bool newPacketReceived = false;

// Callback executed when data is received (ESP32 Core v3.x)
// Keep this fast: only copy target angles here; write to servos & Serial in loop()
void OnDataRecv(const esp_now_recv_info_t * info, const uint8_t *incomingData, int len) {
  if (len == sizeof(incomingAngles)) {
    memcpy(&incomingAngles, incomingData, sizeof(incomingAngles));
    target1 = incomingAngles.angle1;
    target2 = incomingAngles.angle2;
    target3 = incomingAngles.angle3;
    target4 = incomingAngles.angle4;
    target5 = incomingAngles.angle5;
    target6 = incomingAngles.angle6;
    newPacketReceived = true;
  }
}

// Helper: Smooths motion and only updates the servo if it moved past ANGLE_DEADBAND
void updateServoSmooth(Servo &srv, int target, float &smoothVal, int &lastSent) {
  // Exponential Moving Average (EMA) filter
  smoothVal = (SMOOTHING * target) + ((1.0 - SMOOTHING) * smoothVal);
  int roundedAngle = round(smoothVal);

  // Only send a new PWM pulse if the change exceeds the deadband
  if (abs(roundedAngle - lastSent) >= ANGLE_DEADBAND) {
    srv.write(roundedAngle);
    lastSent = roundedAngle;
  }
}

void setup() {
  Serial.begin(115200);
  delay(500); // Brief pause so Serial Monitor catches startup messages
  Serial.println("\n--- Starting ESP-NOW Servo Receiver ---");

  WiFi.mode(WIFI_STA);
  Serial.println("1. Wi-Fi set to Station (STA) mode");

  // Allocate hardware timers explicitly for ESP32Servo to prevent PWM timer conflicts
  ESP32PWM::allocateTimer(0);
  ESP32PWM::allocateTimer(1);
  ESP32PWM::allocateTimer(2);
  ESP32PWM::allocateTimer(3);

  // Set standard 50Hz servo refresh rate
  servo1.setPeriodHertz(50);
  servo2.setPeriodHertz(50);
  servo3.setPeriodHertz(50);
  servo4.setPeriodHertz(50);
  servo5.setPeriodHertz(50);
  servo6.setPeriodHertz(50);

  // Attach all 6 servos
  servo1.attach(SERVO1_PIN, 500, 2400);
  servo2.attach(SERVO2_PIN, 500, 2400);
  servo3.attach(SERVO3_PIN, 500, 2400);
  servo4.attach(SERVO4_PIN, 500, 2400);
  servo5.attach(SERVO5_PIN, 500, 2400);
  servo6.attach(SERVO6_PIN, 500, 2400);
  Serial.println("2. All 6 servos attached at 50Hz");

  if (esp_now_init() != ESP_OK) {
    Serial.println("ERROR: Failed to initialize ESP-NOW");
    return;
  }
  Serial.println("3. ESP-NOW initialized successfully");

  esp_now_register_recv_cb(OnDataRecv);
  Serial.println("--- Setup Complete: Waiting for Controller Data ---\n");
}

void loop() {
  // 1. Run smoothing & PWM updates at a steady 50Hz (every 20ms)
  static unsigned long lastUpdate = 0;
  if (millis() - lastUpdate >= 20) {
    lastUpdate = millis();

    updateServoSmooth(servo1, target1, smooth1, lastSent1);
    updateServoSmooth(servo2, target2, smooth2, lastSent2);
    updateServoSmooth(servo3, target3, smooth3, lastSent3);
    updateServoSmooth(servo4, target4, smooth4, lastSent4);
    updateServoSmooth(servo5, target5, smooth5, lastSent5);
    updateServoSmooth(servo6, target6, smooth6, lastSent6);
  }

  // 2. Print smoothed servo output angles every 100ms when data is arriving
  static unsigned long lastPrint = 0;
  if (newPacketReceived && (millis() - lastPrint >= 100)) {
    lastPrint = millis();
    newPacketReceived = false;

    Serial.printf("S1: %3d° | S2: %3d° | S3: %3d° | S4: %3d° | S5: %3d° | S6: %3d°\n",
                  lastSent1, lastSent2, lastSent3, lastSent4, lastSent5, lastSent6);
  }
}
