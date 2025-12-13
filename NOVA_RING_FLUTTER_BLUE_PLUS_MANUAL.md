# Nova Ring Flutter Blue Plus Integration Manual

Complete guide for integrating and using the Nova Ring smart ring with Flutter using the `flutter_blue_plus` package.

## Table of Contents

1. [Overview](#overview)
2. [Installation](#installation)
3. [Permissions](#permissions)
4. [Basic Usage](#basic-usage)
5. [API Reference](#api-reference)
6. [Streams and Data](#streams-and-data)
7. [Command Reference](#command-reference)
8. [GATT UUIDs](#gatt-uuids)
9. [Complete Example](#complete-example)
10. [Troubleshooting](#troubleshooting)

---

## Overview

The Nova Ring is a smart ring that provides various health metrics including:
- **Heart Rate (HR)**: Real-time heart rate in BPM
- **Heart Rate Variability (HRV)**: HRV measurements
- **Stress Level**: Stress measurements (0-100)
- **Blood Oxygen (SpO2)**: Oxygen saturation percentage (70-100%)
- **Body Temperature**: Temperature measurements with timing support
- **Battery Level**: Device battery percentage
- **Device Settings**: Ring color, size, and type information
- **Wear State**: Whether the ring is being worn

This manual covers the `NovaRingBleClient` class which provides a high-level interface for communicating with the Nova Ring via Bluetooth Low Energy (BLE).

---

## Installation

### 1. Add Dependencies

Add `flutter_blue_plus` to your `pubspec.yaml`:

```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_blue_plus: ^2.0.2
```

### 2. Import the Client

```dart
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'ble/novaring_ble_client.dart';
```

---

## Permissions

### Android

Add the following permissions to `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.BLUETOOTH" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" />
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
```

For Android 12+ (API 31+), also add:

```xml
<uses-feature android:name="android.hardware.bluetooth_le" android:required="true" />
```

### iOS

Add to `ios/Runner/Info.plist`:

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>This app needs Bluetooth to connect to your Nova Ring</string>
<key>NSBluetoothPeripheralUsageDescription</key>
<string>This app needs Bluetooth to connect to your Nova Ring</string>
```

---

## Basic Usage

### 1. Create a Client Instance

```dart
final client = NovaRingBleClient();
```

### 2. Check Bluetooth Availability

```dart
// Check if Bluetooth is available
final adapterState = await FlutterBluePlus.adapterState.first;
if (adapterState != BluetoothAdapterState.on) {
  // Request to turn on Bluetooth
  await FlutterBluePlus.turnOn();
}
```

### 3. Scan for Devices

```dart
// Start scanning
await client.startScan(timeout: const Duration(seconds: 6));

// Listen to scan results
client.scanResults.listen((results) {
  for (var result in results) {
    print('Found device: ${result.device.name} (${result.device.remoteId})');
  }
});

// Stop scanning
await client.stopScan();
```

### 4. Connect to Device

```dart
// Get device from scan results
final device = scanResults.first.device;

// Connect
await client.connectToDevice(device);

// Listen to connection state
client.connectionStateStream.listen((state) {
  print('Connection state: $state');
  if (state == BluetoothConnectionState.connected) {
    print('Connected successfully!');
  }
});
```

### 5. Read Battery Level

```dart
final batteryLevel = await client.readBatteryLevel();
if (batteryLevel != null) {
  print('Battery: $batteryLevel%');
}
```

### 6. Start Measurements

```dart
// Start heart rate measurement
await client.startHeartRate();

// Start HRV measurement
await client.startHrv();

// Start stress measurement
await client.startStress();

// Start SpO2 measurement (takes 30-60 seconds)
await client.startBloodOxygen();
```

### 7. Listen to Measurement Data

```dart
// Heart Rate
client.heartRateStream.listen((bpm) {
  print('Heart Rate: $bpm BPM');
});

// HRV
client.hrvStream.listen((hrv) {
  print('HRV: $hrv');
});

// Stress
client.stressStream.listen((stress) {
  print('Stress: $stress');
});

// SpO2
client.spo2Stream.listen((spo2) {
  print('SpO2: $spo2%');
});
```

### 8. Stop Measurements

```dart
await client.stopHeartRate();
await client.stopHrv();
await client.stopStress();
await client.stopBloodOxygen();
```

### 9. Disconnect

```dart
await client.disconnect();
```

### 10. Cleanup

```dart
await client.dispose();
```

---

## API Reference

### NovaRingBleClient Class

#### Constructor

```dart
NovaRingBleClient()
```

Creates a new instance of the Nova Ring BLE client.

#### Methods

##### Connection Methods

**`Future<void> startScan({Duration timeout = const Duration(seconds: 6)})`**

Starts scanning for BLE devices. The scan will automatically stop after the timeout duration.

**Parameters:**
- `timeout`: Duration to scan for devices (default: 6 seconds)

**Example:**
```dart
await client.startScan(timeout: const Duration(seconds: 10));
```

---

**`Future<void> stopScan()`**

Stops the current scan operation.

**Example:**
```dart
await client.stopScan();
```

---

**`Future<void> connectToDevice(BluetoothDevice device)`**

Connects to a Nova Ring device.

**Parameters:**
- `device`: The BluetoothDevice instance to connect to

**Example:**
```dart
final device = scanResults.first.device;
await client.connectToDevice(device);
```

**Note:** The connection will automatically discover services and characteristics, and set up notifications.

---

**`Future<void> disconnect()`**

Disconnects from the connected device.

**Example:**
```dart
await client.disconnect();
```

---

##### Measurement Methods

**`Future<void> startHeartRate()`**

Starts heart rate measurement. Data will be available via `heartRateStream`.

**Example:**
```dart
await client.startHeartRate();
```

---

**`Future<void> stopHeartRate()`**

Stops heart rate measurement.

**Example:**
```dart
await client.stopHeartRate();
```

---

**`Future<void> startHrv()`**

Starts HRV (Heart Rate Variability) measurement. Data will be available via `hrvStream`.

**Example:**
```dart
await client.startHrv();
```

---

**`Future<void> stopHrv()`**

Stops HRV measurement.

**Example:**
```dart
await client.stopHrv();
```

---

**`Future<void> startStress()`**

Starts stress level measurement. Data will be available via `stressStream`.

**Example:**
```dart
await client.startStress();
```

---

**`Future<void> stopStress()`**

Stops stress measurement.

**Example:**
```dart
await client.stopStress();
```

---

**`Future<void> startBloodOxygen()`**

Starts SpO2 (Blood Oxygen) measurement. This measurement typically takes 30-60 seconds to complete. The client automatically polls for results after starting the measurement.

**Example:**
```dart
await client.startBloodOxygen();
```

**Note:** SpO2 measurement requires the ring to be worn and may take up to 2 minutes. The ring will flash red during measurement.

---

**`Future<void> stopBloodOxygen()`**

Stops SpO2 measurement and polling.

**Example:**
```dart
await client.stopBloodOxygen();
```

---

##### Battery Methods

**`Future<int?> readBatteryLevel()`**

Reads the current battery level of the ring.

**Returns:** Battery percentage (0-100) or `null` if reading fails.

**Example:**
```dart
final battery = await client.readBatteryLevel();
if (battery != null) {
  print('Battery: $battery%');
}
```

---

##### Temperature Methods

**`Future<void> enableTimingTemp()`**

Enables automatic temperature timing measurements. The ring will periodically measure temperature automatically.

**Example:**
```dart
await client.enableTimingTemp();
```

---

**`Future<void> disableTimingTemp()`**

Disables automatic temperature timing measurements.

**Example:**
```dart
await client.disableTimingTemp();
```

---

**`Future<void> queryTimingTempState()`**

Queries whether temperature timing is currently enabled or disabled. The result will be available via `temperatureTimingStateStream`.

**Example:**
```dart
await client.queryTimingTempState();
```

---

**`Future<void> queryHistoryTemp()`**

Queries temperature history data. This automatically requests all 4 pages of historical temperature data. Results will be available via `temperatureHistoryStream`.

**Example:**
```dart
await client.queryHistoryTemp();
```

**Note:** Temperature history is returned in 4 separate pages. Each page contains multiple temperature readings stored as little-endian 16-bit integers (e.g., 0x6401 = 356 = 35.6°C).

---

##### Device Info Methods

**`Future<void> querySettingInfo()`**

Queries device settings information (color, size, type). Results will be available via `deviceSettingsStream`.

**Example:**
```dart
await client.querySettingInfo();
```

**Note:** The command format may need verification. Check the implementation for the latest command bytes.

---

##### Utility Methods

**`Future<void> dispose()`**

Cleans up all resources, closes streams, and disconnects from the device. Always call this when done with the client.

**Example:**
```dart
await client.dispose();
```

---

#### Streams

All streams are broadcast streams, meaning multiple listeners can subscribe to them.

##### `Stream<List<ScanResult>> scanResults`

Stream of scan results. Emits a list of discovered devices whenever new devices are found.

**Example:**
```dart
client.scanResults.listen((results) {
  for (var result in results) {
    print('Device: ${result.device.name}');
  }
});
```

---

##### `Stream<BluetoothConnectionState> connectionStateStream`

Stream of connection state changes.

**Example:**
```dart
client.connectionStateStream.listen((state) {
  switch (state) {
    case BluetoothConnectionState.connected:
      print('Connected');
      break;
    case BluetoothConnectionState.disconnected:
      print('Disconnected');
      break;
    case BluetoothConnectionState.connecting:
      print('Connecting...');
      break;
    case BluetoothConnectionState.disconnecting:
      print('Disconnecting...');
      break;
  }
});
```

---

##### `Stream<int> heartRateStream`

Stream of heart rate measurements in BPM (Beats Per Minute).

**Example:**
```dart
client.heartRateStream.listen((bpm) {
  print('Heart Rate: $bpm BPM');
});
```

**Value Range:** Typically 40-200 BPM

---

##### `Stream<int> hrvStream`

Stream of HRV (Heart Rate Variability) measurements.

**Example:**
```dart
client.hrvStream.listen((hrv) {
  print('HRV: $hrv');
});
```

**Value Range:** Typically 0-200

---

##### `Stream<int> stressStream`

Stream of stress level measurements.

**Example:**
```dart
client.stressStream.listen((stress) {
  print('Stress Level: $stress');
});
```

**Value Range:** 0-100

---

##### `Stream<int> spo2Stream`

Stream of SpO2 (Blood Oxygen) measurements in percentage.

**Example:**
```dart
client.spo2Stream.listen((spo2) {
  print('SpO2: $spo2%');
});
```

**Value Range:** 70-100%

**Note:** SpO2 measurements take 30-60 seconds to complete. The ring will flash red during measurement.

---

##### `Stream<bool> temperatureTimingStateStream`

Stream of temperature timing state changes (enabled/disabled).

**Example:**
```dart
client.temperatureTimingStateStream.listen((isEnabled) {
  print('Temperature timing: ${isEnabled ? "Enabled" : "Disabled"}');
});
```

---

##### `Stream<List<double>> temperatureHistoryStream`

Stream of temperature history data. Each emission contains a list of temperature values from one page of history data.

**Example:**
```dart
client.temperatureHistoryStream.listen((temperatures) {
  print('Received ${temperatures.length} temperature readings');
  for (var temp in temperatures) {
    print('Temperature: ${temp.toStringAsFixed(1)}°C');
  }
});
```

**Note:** Temperature values are in Celsius. The history query returns 4 pages, each containing multiple readings.

---

##### `Stream<Map<String, dynamic>> deviceSettingsStream`

Stream of device settings information.

**Example:**
```dart
client.deviceSettingsStream.listen((settings) {
  print('Color: ${settings['color']}'); // 'silver' or 'gold'
  print('Size: ${settings['size']}');
  print('Type: ${settings['type']}');
});
```

**Settings Map:**
- `color`: String - "silver" (0x01) or "gold" (other values)
- `size`: int - Ring size
- `type`: int - Ring type

---

##### `Stream<List<int>> rawPacketStream`

Stream of raw BLE packets received from the device. Useful for debugging.

**Example:**
```dart
client.rawPacketStream.listen((packet) {
  final hex = packet.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
  print('Raw packet: $hex');
});
```

---

## Streams and Data

### Subscribing to Multiple Streams

```dart
// Subscribe to all measurement streams
final subscriptions = <StreamSubscription>[];

subscriptions.add(client.heartRateStream.listen((bpm) {
  print('HR: $bpm');
}));

subscriptions.add(client.hrvStream.listen((hrv) {
  print('HRV: $hrv');
}));

subscriptions.add(client.stressStream.listen((stress) {
  print('Stress: $stress');
}));

subscriptions.add(client.spo2Stream.listen((spo2) {
  print('SpO2: $spo2%');
}));

// Don't forget to cancel subscriptions
for (var sub in subscriptions) {
  await sub.cancel();
}
```

### Handling Stream Errors

```dart
client.heartRateStream.listen(
  (bpm) => print('HR: $bpm'),
  onError: (error) => print('Error: $error'),
  cancelOnError: false, // Continue listening after error
);
```

---

## Command Reference

### Command Format

All commands are sent as byte arrays to the control characteristic. Commands follow the vendor-specific format starting with `0xFD 0xDA`.

### Measurement Commands

| Command | Bytes | Description |
|---------|-------|-------------|
| Start Heart Rate | `FD DA 10 07 01 09 01` | Start heart rate measurement |
| Stop Heart Rate | `FD DA 10 07 01 09 00` | Stop heart rate measurement |
| Start HRV | `FD DA 10 07 01 0A 01` | Start HRV measurement |
| Stop HRV | `FD DA 10 07 01 0A 00` | Stop HRV measurement |
| Start Stress | `FD DA 10 07 01 0E 01` | Start stress measurement |
| Stop Stress | `FD DA 10 07 01 0E 00` | Stop stress measurement |
| Start SpO2 | `FD DA 10 07 01 0B 01` | Start SpO2 measurement |
| Stop SpO2 | `FD DA 10 07 01 0B 00` | Stop SpO2 measurement |

### Temperature Commands

| Command | Bytes | Description |
|---------|-------|-------------|
| Enable Timing Temp | `FD DA 10 06 02 15` | Enable automatic temperature timing |
| Disable Timing Temp | `FD DA 10 07 01 0D 00` | Disable automatic temperature timing |
| Query Timing State | `FD DA 10 06 05 00` | Query if timing temp is enabled |
| Query History (Page 0) | `FD DA 10 08 02 16 00 00` | Query temperature history page 0 |
| Query History (Page 1) | `FD DA 10 08 02 16 00 01` | Query temperature history page 1 |
| Query History (Page 2) | `FD DA 10 08 02 16 00 02` | Query temperature history page 2 |
| Query History (Page 3) | `FD DA 10 08 02 16 00 03` | Query temperature history page 3 |

### Response Format

#### Measurement Responses

Measurement data packets follow the format:
- **7-byte packets**: `FD DA 10 07 01 [TYPE] [VALUE]`
- **8-byte packets**: `FD DA 10 08 01 [TYPE] [VALUE_LOW] [VALUE_HIGH]`

**Type Bytes:**
- `0x09`: Heart Rate
- `0x0A`: HRV
- `0x0E`: Stress
- `0x0B`: SpO2

#### Temperature Timing State Response

Format: `FD DA 10 09 05 00 [STATE] [SIZE] [UNKNOWN]`
- `STATE`: `0x01` = Enabled, `0x00` = Disabled

#### Temperature History Response

Format: `FD DA 10 98 02 16 00 [PAGE] [DATA...]`

Temperature values are stored as little-endian 16-bit integers:
- `0x6401` = 356 = 35.6°C
- `0x0000` = No data / invalid reading

---

## GATT UUIDs

### Services

| Service | UUID | Description |
|---------|------|-------------|
| Main Service | `0000fdda-0000-1000-8000-00805f9b34fb` | Primary vendor service |
| Heart Rate Service | `0000180d-0000-1000-8000-00805f9b34fb` | Standard heart rate service |
| Battery Service | `0000180f-0000-1000-8000-00805f9b34fb` | Standard battery service |

### Characteristics

| Characteristic | UUID | Description |
|----------------|------|-------------|
| Control | `0000fdd2-0000-1000-8000-00805f9b34fb` | Write commands here |
| Notify Primary | `0000fdd3-0000-1000-8000-00805f9b34fb` | Receive notifications |
| Notify Secondary | `0000fdd1-0000-1000-8000-00805f9b34fb` | Receive notifications |
| Heart Rate Measurement | `00002a37-0000-1000-8000-00805f9b34fb` | Heart rate data |
| Battery Level | `00002a19-0000-1000-8000-00805f9b34fb` | Battery level |

---

## Complete Example

Here's a complete example of using the Nova Ring client:

```dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'ble/novaring_ble_client.dart';

class NovaRingExample extends StatefulWidget {
  @override
  _NovaRingExampleState createState() => _NovaRingExampleState();
}

class _NovaRingExampleState extends State<NovaRingExample> {
  final _client = NovaRingBleClient();
  
  List<ScanResult> _devices = [];
  BluetoothConnectionState _connectionState = 
      BluetoothConnectionState.disconnected;
  
  int? _battery;
  int? _heartRate;
  int? _hrv;
  int? _stress;
  int? _spo2;
  bool? _tempTimingEnabled;
  List<double> _tempHistory = [];
  
  StreamSubscription? _scanSub;
  StreamSubscription? _connSub;
  StreamSubscription? _hrSub;
  StreamSubscription? _hrvSub;
  StreamSubscription? _stressSub;
  StreamSubscription? _spo2Sub;
  StreamSubscription? _batterySub;
  StreamSubscription? _tempStateSub;
  StreamSubscription? _tempHistorySub;

  @override
  void initState() {
    super.initState();
    _setupListeners();
  }

  void _setupListeners() {
    _scanSub = _client.scanResults.listen((results) {
      setState(() => _devices = results);
    });

    _connSub = _client.connectionStateStream.listen((state) {
      setState(() => _connectionState = state);
    });

    _hrSub = _client.heartRateStream.listen((bpm) {
      setState(() => _heartRate = bpm);
    });

    _hrvSub = _client.hrvStream.listen((hrv) {
      setState(() => _hrv = hrv);
    });

    _stressSub = _client.stressStream.listen((stress) {
      setState(() => _stress = stress);
    });

    _spo2Sub = _client.spo2Stream.listen((spo2) {
      setState(() => _spo2 = spo2);
    });

    _tempStateSub = _client.temperatureTimingStateStream.listen((enabled) {
      setState(() => _tempTimingEnabled = enabled);
    });

    _tempHistorySub = _client.temperatureHistoryStream.listen((temps) {
      setState(() => _tempHistory = temps);
    });
  }

  Future<void> _scan() async {
    await _client.startScan(timeout: const Duration(seconds: 6));
  }

  Future<void> _connect(BluetoothDevice device) async {
    await _client.connectToDevice(device);
  }

  Future<void> _readBattery() async {
    final battery = await _client.readBatteryLevel();
    setState(() => _battery = battery);
  }

  Future<void> _startMeasurements() async {
    await _client.startHeartRate();
    await _client.startHrv();
    await _client.startStress();
    await _client.startBloodOxygen();
  }

  Future<void> _stopMeasurements() async {
    await _client.stopHeartRate();
    await _client.stopHrv();
    await _client.stopStress();
    await _client.stopBloodOxygen();
  }

  Future<void> _enableTempTiming() async {
    await _client.enableTimingTemp();
  }

  Future<void> _queryTempHistory() async {
    await _client.queryHistoryTemp();
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    _connSub?.cancel();
    _hrSub?.cancel();
    _hrvSub?.cancel();
    _stressSub?.cancel();
    _spo2Sub?.cancel();
    _batterySub?.cancel();
    _tempStateSub?.cancel();
    _tempHistorySub?.cancel();
    _client.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Nova Ring Example')),
      body: ListView(
        padding: EdgeInsets.all(16),
        children: [
          // Connection Status
          Card(
            child: ListTile(
              title: Text('Connection'),
              subtitle: Text(_connectionState.toString()),
              trailing: ElevatedButton(
                onPressed: _scan,
                child: Text('Scan'),
              ),
            ),
          ),
          
          // Device List
          if (_devices.isNotEmpty)
            Card(
              child: Column(
                children: _devices.map((result) {
                  return ListTile(
                    title: Text(result.device.name ?? 'Unknown'),
                    subtitle: Text(result.device.remoteId.toString()),
                    trailing: ElevatedButton(
                      onPressed: () => _connect(result.device),
                      child: Text('Connect'),
                    ),
                  );
                }).toList(),
              ),
            ),
          
          // Battery
          Card(
            child: ListTile(
              title: Text('Battery'),
              subtitle: Text(_battery != null ? '$_battery%' : 'Not read'),
              trailing: ElevatedButton(
                onPressed: _readBattery,
                child: Text('Read'),
              ),
            ),
          ),
          
          // Measurements
          Card(
            child: Column(
              children: [
                ListTile(title: Text('Measurements')),
                ListTile(
                  title: Text('Heart Rate'),
                  trailing: Text(_heartRate != null ? '$_heartRate BPM' : '-'),
                ),
                ListTile(
                  title: Text('HRV'),
                  trailing: Text(_hrv != null ? '$_hrv' : '-'),
                ),
                ListTile(
                  title: Text('Stress'),
                  trailing: Text(_stress != null ? '$_stress' : '-'),
                ),
                ListTile(
                  title: Text('SpO2'),
                  trailing: Text(_spo2 != null ? '$_spo2%' : '-'),
                ),
                ButtonBar(
                  children: [
                    ElevatedButton(
                      onPressed: _startMeasurements,
                      child: Text('Start'),
                    ),
                    ElevatedButton(
                      onPressed: _stopMeasurements,
                      child: Text('Stop'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          // Temperature
          Card(
            child: Column(
              children: [
                ListTile(title: Text('Temperature')),
                ListTile(
                  title: Text('Timing Enabled'),
                  trailing: Text(_tempTimingEnabled != null 
                      ? (_tempTimingEnabled! ? 'Yes' : 'No') 
                      : '-'),
                ),
                ListTile(
                  title: Text('History'),
                  subtitle: Text(_tempHistory.length > 0 
                      ? '${_tempHistory.length} readings' 
                      : 'No data'),
                ),
                ButtonBar(
                  children: [
                    ElevatedButton(
                      onPressed: _enableTempTiming,
                      child: Text('Enable Timing'),
                    ),
                    ElevatedButton(
                      onPressed: _queryTempHistory,
                      child: Text('Query History'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
```

---

## Troubleshooting

### Common Issues

#### 1. Device Not Found During Scan

**Problem:** No devices appear in scan results.

**Solutions:**
- Ensure Bluetooth is enabled on the device
- Make sure the ring is powered on and in pairing mode
- Try increasing the scan timeout: `startScan(timeout: Duration(seconds: 10))`
- Check that location permissions are granted (required for BLE scanning on Android)
- Ensure the ring is not already connected to another device

---

#### 2. Connection Fails

**Problem:** Connection attempt fails or times out.

**Solutions:**
- Ensure the ring is not connected to another device
- Try disconnecting and reconnecting
- Check that the ring is within range (typically 10 meters)
- Verify the device is actually a Nova Ring (check the device name or MAC address)
- Restart Bluetooth on your phone/tablet

---

#### 3. No Measurement Data Received

**Problem:** Measurements are started but no data appears in streams.

**Solutions:**
- Ensure the ring is properly worn (especially for SpO2 and heart rate)
- Check that notifications are properly set up (the client does this automatically)
- Verify the connection is still active: `connectionStateStream`
- For SpO2, wait 30-60 seconds as the measurement takes time
- Check the `rawPacketStream` to see if packets are being received

---

#### 4. SpO2 Measurement Not Working

**Problem:** SpO2 measurement doesn't return results.

**Solutions:**
- Ensure the ring is properly worn on the finger
- Wait at least 30-60 seconds for the measurement to complete
- The ring should flash red during measurement - if it doesn't, the command may not have been sent correctly
- Check that the ring is not in a low battery state
- Try stopping and restarting the measurement

---

#### 5. Temperature History Not Received

**Problem:** Temperature history query doesn't return data.

**Solutions:**
- The history query sends 4 separate requests (one per page)
- Wait a few seconds for all pages to be received
- Check `temperatureHistoryStream` - data may arrive in multiple emissions (one per page)
- Ensure temperature timing was enabled previously to generate history data

---

#### 6. Battery Level Returns Null

**Problem:** `readBatteryLevel()` returns `null`.

**Solutions:**
- Ensure the device is connected
- Wait a moment after connection for services to be discovered
- Try reading again after a short delay
- Check the connection state

---

#### 7. Stream Not Emitting Data

**Problem:** Subscribed to a stream but no data is received.

**Solutions:**
- Ensure you've started the corresponding measurement
- Check that the subscription is active (not cancelled)
- Verify the connection is still active
- Try unsubscribing and resubscribing
- Check for errors in the stream: `stream.listen(..., onError: (e) => print(e))`

---

#### 8. Android 12+ Permission Issues

**Problem:** App crashes or can't scan on Android 12+.

**Solutions:**
- Ensure all required permissions are in `AndroidManifest.xml` (see [Permissions](#permissions))
- Request runtime permissions before scanning:
  ```dart
  await FlutterBluePlus.requestEnable();
  ```
- For Android 12+, ensure `BLUETOOTH_SCAN` and `BLUETOOTH_CONNECT` permissions are declared

---

### Debug Tips

1. **Enable Debug Logging:**
   ```dart
   // The client already includes debug prints
   // Check your console/logcat for messages starting with "RECEIVE" or "SEND"
   ```

2. **Monitor Raw Packets:**
   ```dart
   client.rawPacketStream.listen((packet) {
     final hex = packet.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
     print('Raw: $hex');
   });
   ```

3. **Check Connection State:**
   ```dart
   client.connectionStateStream.listen((state) {
     print('Connection: $state');
   });
   ```

4. **Verify Service Discovery:**
   - After connection, the client automatically discovers services
   - Check logs for any service discovery errors

---

## Additional Notes

### Measurement Timing

- **Heart Rate**: Updates every 1-2 seconds during measurement
- **HRV**: Updates periodically during measurement
- **Stress**: Updates periodically during measurement
- **SpO2**: Single measurement takes 30-60 seconds, ring flashes red during measurement
- **Temperature**: Timing measurements occur automatically when enabled

### Data Ranges

- **Heart Rate**: 40-200 BPM (typical)
- **HRV**: 0-200 (typical)
- **Stress**: 0-100
- **SpO2**: 70-100%
- **Temperature**: 30.0-40.0°C (typical body temperature range)

### Best Practices

1. **Always dispose the client** when done to free resources
2. **Cancel stream subscriptions** to prevent memory leaks
3. **Check connection state** before sending commands
4. **Handle errors** in stream subscriptions
5. **Wait for connection** before starting measurements
6. **Stop measurements** before disconnecting
7. **Request permissions** before scanning on Android

### Thread Safety

The `NovaRingBleClient` is not thread-safe. All methods should be called from the same isolate. Streams can be listened to from any isolate, but command methods should be called from the main isolate.

---

## Support

For issues or questions:
1. Check the troubleshooting section above
2. Review the example code in `example/lib/direct_ble_screen.dart`
3. Check the raw packet stream for debugging
4. Verify all permissions are correctly set

---

## Version History

- **v1.0.0**: Initial implementation with flutter_blue_plus 2.0.2
  - Basic measurements (HR, HRV, Stress, SpO2)
  - Battery reading
  - Temperature timing and history
  - Device settings query

---

**Last Updated:** 2024

