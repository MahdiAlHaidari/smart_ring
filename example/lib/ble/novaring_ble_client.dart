import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

class NovaRingGatt {
  static final Guid mainService = Guid('0000fdda-0000-1000-8000-00805f9b34fb');
  static final Guid notifyPrimary = Guid(
    '0000fdd3-0000-1000-8000-00805f9b34fb',
  );
  static final Guid notifySecondary = Guid(
    '0000fdd1-0000-1000-8000-00805f9b34fb',
  );
  static final Guid control = Guid('0000fdd2-0000-1000-8000-00805f9b34fb');

  static final Guid heartRateService = Guid(
    '0000180d-0000-1000-8000-00805f9b34fb',
  );
  static final Guid heartRateMeasurement = Guid(
    '00002a37-0000-1000-8000-00805f9b34fb',
  );

  static final Guid batteryService = Guid(
    '0000180f-0000-1000-8000-00805f9b34fb',
  );
  static final Guid batteryLevel = Guid('00002a19-0000-1000-8000-00805f9b34fb');
}

class NovaRingCommands {
  // Corrected commands based on Wireshark analysis
  // 0x09: Heart Rate
  // 0x0A: HRV
  // 0x0E: Stress
  // 0x0B: SpO2

  static const startHeartRate = [0xfd, 0xda, 0x10, 0x07, 0x01, 0x09, 0x01];
  static const stopHeartRate = [0xfd, 0xda, 0x10, 0x07, 0x01, 0x09, 0x00];

  static const startHrv = [0xfd, 0xda, 0x10, 0x07, 0x01, 0x0a, 0x01];
  static const stopHrv = [0xfd, 0xda, 0x10, 0x07, 0x01, 0x0a, 0x00];

  static const startStress = [0xfd, 0xda, 0x10, 0x07, 0x01, 0x0e, 0x01];
  static const stopStress = [0xfd, 0xda, 0x10, 0x07, 0x01, 0x0e, 0x00];

  static const startBloodOxygen = [0xfd, 0xda, 0x10, 0x07, 0x01, 0x0b, 0x01];
  static const stopBloodOxygen = [0xfd, 0xda, 0x10, 0x07, 0x01, 0x0b, 0x00];

  // Temperature commands (from Wireshark analysis)
  // Enable timing temp: FD DA 10 07 01 0D 01
  // Disable timing temp: FD DA 10 07 01 0D 00
  // Query timing temp state: FD DA 10 06 02 15 (response indicates state)
  // Query history temp: FD DA 10 08 02 16 00 XX (XX = 0x00, 0x01, 0x02, 0x03 for 4 pages)
  static const enableTimingTemp = [0xfd, 0xda, 0x10, 0x07, 0x01, 0x0d, 0x01];
  static const disableTimingTemp = [0xfd, 0xda, 0x10, 0x07, 0x01, 0x0d, 0x00];
  static const queryTimingTempState = [0xfd, 0xda, 0x10, 0x06, 0x02, 0x15];

  // Query history temp - returns 4 pages (0x00, 0x01, 0x02, 0x03)
  // Format: FD DA 10 08 02 16 00 [PAGE]
  static List<int> queryHistoryTempPage(int page) {
    if (page < 0 || page > 3) page = 0;
    return [0xfd, 0xda, 0x10, 0x08, 0x02, 0x16, 0x00, page];
  }

  // Device info command (query setting info)
  // Request: FD DA 10 06 05 00 (same command as queryTimingTempState, but response format differs)
  // Response: FD DA 10 09 05 00 [COLOR] [SIZE] [TYPE]
  // Note: Last three bytes are: color (01=silver, other=gold), size, type
  static const querySettingInfo = [0xfd, 0xda, 0x10, 0x06, 0x05, 0x00];
}

class NovaRingBleClient {
  NovaRingBleClient();

  BluetoothDevice? _device;
  BluetoothCharacteristic? _controlChar;
  BluetoothCharacteristic? _notifyA;
  BluetoothCharacteristic? _notifyB;
  BluetoothCharacteristic? _heartRateChar;
  BluetoothCharacteristic? _batteryChar;
  final List<BluetoothCharacteristic> _allNotifyCharacteristics = [];
  Timer? _spo2PollTimer;
  Timer? _spo2PollTimeout;

  final _rawPackets = StreamController<List<int>>.broadcast();
  final _heartRates = StreamController<int>.broadcast();
  final _hrv = StreamController<int>.broadcast();
  final _stress = StreamController<int>.broadcast();
  final _spo2 = StreamController<int>.broadcast();
  final _connectionStates =
      StreamController<BluetoothConnectionState>.broadcast();
  final _temperatureTimingState = StreamController<bool>.broadcast();
  final _temperatureHistory = StreamController<List<double>>.broadcast();
  final _deviceSettings = StreamController<Map<String, dynamic>>.broadcast();

  Stream<List<int>> get rawPacketStream => _rawPackets.stream;
  Stream<int> get heartRateStream => _heartRates.stream;
  Stream<int> get hrvStream => _hrv.stream;
  Stream<int> get stressStream => _stress.stream;
  Stream<int> get spo2Stream => _spo2.stream;
  Stream<BluetoothConnectionState> get connectionStateStream =>
      _connectionStates.stream;
  Stream<bool> get temperatureTimingStateStream =>
      _temperatureTimingState.stream;
  Stream<List<double>> get temperatureHistoryStream =>
      _temperatureHistory.stream;
  Stream<Map<String, dynamic>> get deviceSettingsStream =>
      _deviceSettings.stream;

  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;

  Future<void> startScan({
    Duration timeout = const Duration(seconds: 6),
  }) async {
    await FlutterBluePlus.stopScan();
    await FlutterBluePlus.startScan(
      // Avoid filtering to catch devices that don’t advertise the primary UUID
      withServices: const [],
      timeout: timeout,
    );
  }

  Future<void> stopScan() => FlutterBluePlus.stopScan();

  Future<void> connectToDevice(BluetoothDevice device) async {
    _device = device;
    try {
      await device.connect(
        license: License.free,
        timeout: const Duration(seconds: 12),
        autoConnect: false,
      );
    } on FlutterBluePlusException catch (e) {
      final desc = (e.description ?? '').toLowerCase();
      final fn = e.function.toLowerCase();
      final isAlreadyConnected =
          desc.contains('already') && desc.contains('connect');
      if (!isAlreadyConnected && !fn.contains('already_connect')) {
        rethrow;
      }
    }

    device.connectionState.listen(_connectionStates.add);
    await _discoverAndBind(device);
  }

  Future<void> disconnect() async {
    await _device?.disconnect();
    _device = null;
  }

  Future<void> _discoverAndBind(BluetoothDevice device) async {
    final services = await device.discoverServices();
    debugPrint('=== Service Discovery ===');
    for (final service in services) {
      debugPrint('Service: ${service.serviceUuid}');
      for (final c in service.characteristics) {
        final props = c.properties;
        debugPrint(
          '  Characteristic: ${c.characteristicUuid} - '
          'read:${props.read} write:${props.write} notify:${props.notify} '
          'indicate:${props.indicate}',
        );

        if (service.serviceUuid == NovaRingGatt.mainService) {
          if (c.characteristicUuid == NovaRingGatt.control) {
            _controlChar = c;
          } else if (c.characteristicUuid == NovaRingGatt.notifyPrimary) {
            _notifyA = c;
          } else if (c.characteristicUuid == NovaRingGatt.notifySecondary) {
            _notifyB = c;
          }

          // Enable notifications on ALL characteristics in main service that support it
          if (props.notify || props.indicate) {
            _allNotifyCharacteristics.add(c);
            await _bindNotify(c);
          }
        }

        if (service.serviceUuid == NovaRingGatt.heartRateService) {
          if (c.characteristicUuid == NovaRingGatt.heartRateMeasurement) {
            _heartRateChar = c;
          }
        }

        if (service.serviceUuid == NovaRingGatt.batteryService) {
          if (c.characteristicUuid == NovaRingGatt.batteryLevel) {
            _batteryChar = c;
          }
        }
      }
    }
    debugPrint('=== End Service Discovery ===');

    // Also bind the specific ones we know about
    if (_notifyA != null && !_allNotifyCharacteristics.contains(_notifyA!)) {
      await _bindNotify(_notifyA!);
    }
    if (_notifyB != null && !_allNotifyCharacteristics.contains(_notifyB!)) {
      await _bindNotify(_notifyB!);
    }
    if (_heartRateChar != null) await _bindHeartRate(_heartRateChar!);
  }

  Future<void> _bindNotify(BluetoothCharacteristic characteristic) async {
    await characteristic.setNotifyValue(true);
    debugPrint('Enabled notifications on ${characteristic.characteristicUuid}');
    characteristic.onValueReceived.listen((data) {
      if (data.isNotEmpty) {
        _rawPackets.add(List<int>.from(data));
        final hex = data
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join(' ');
        debugPrint(
          'NOTIFICATION from ${characteristic.characteristicUuid}: [$hex]',
        );
        _parseVendorPacket(data);
      }
    });
  }

  // Temperature history data accumulator
  final List<int> _tempHistoryBuffer = [];

  void _parseVendorPacket(List<int> data) {
    // Basic validation for Nova Ring vendor packet
    // Header: FD DA
    if (data.length < 6 || data[0] != 0xFD || data[1] != 0xDA) {
      debugPrint(
        'Invalid packet: ${data.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ')}',
      );
      return;
    }

    // Check for temperature history response (large packets: FD DA 10 98 02 16 00 [PAGE] ...)
    if (data.length > 10 &&
        data[2] == 0x10 &&
        data[3] == 0x98 &&
        data[4] == 0x02 &&
        data[5] == 0x16) {
      _parseTemperatureHistory(data);
      return;
    }

    // Check for temperature timing state response
    // Format: FD DA 10 07 02 15 [STATE]
    // STATE: 00 = disabled, 01 = enabled
    if (data.length >= 7 &&
        data[0] == 0xFD &&
        data[1] == 0xDA &&
        data[2] == 0x10 &&
        data[3] == 0x07 &&
        data[4] == 0x02 &&
        data[5] == 0x15) {
      final state = data[6] == 0x01; // 01 = enabled, 00 = disabled
      debugPrint(
        'RECEIVE Temperature Timing State: ${state ? "Enabled" : "Disabled"}',
      );
      _temperatureTimingState.add(state);
      return;
    }

    // Check for device settings response
    // Format: FD DA 10 09 05 00 [COLOR] [SIZE] [TYPE]
    if (data.length >= 9 &&
        data[0] == 0xFD &&
        data[1] == 0xDA &&
        data[2] == 0x10 &&
        data[3] == 0x09 &&
        data[4] == 0x05 &&
        data[5] == 0x00) {
      debugPrint('RECEIVE: Detected device settings response');
      debugPrint(
        'RECEIVE: Full packet (${data.length} bytes): ${data.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ')}',
      );
      if (data.length >= 9) {
        debugPrint(
          'RECEIVE: Byte[6] = 0x${data[6].toRadixString(16).padLeft(2, '0')} (${data[6]})',
        );
        debugPrint(
          'RECEIVE: Byte[7] = 0x${data[7].toRadixString(16).padLeft(2, '0')} (${data[7]})',
        );
        debugPrint(
          'RECEIVE: Byte[8] = 0x${data[8].toRadixString(16).padLeft(2, '0')} (${data[8]})',
        );
      }
      _parseDeviceSettings(data);
      return;
    }

    // Device settings is now handled in the timing state check above
    // since they share the same response format but different meaning

    // Packet structure analysis from Wireshark:
    // 7-byte packets: FD DA 10 07 01 [TYPE] [VALUE]
    // 8-byte packets: FD DA 10 08 01 [TYPE] [VALUE_LOW] [VALUE_HIGH]
    // Some packets may have different structures

    final packetLength = data.length;
    final type = data[5];
    int? value;
    String? measurementType;

    // Handle different packet lengths
    if (packetLength == 7) {
      // 7-byte packet: value is single byte at position 6
      value = data[6];
    } else if (packetLength >= 8) {
      // 8-byte packet: value might be at position 6 (single byte) or 6-7 (little endian)
      // For SpO2 specifically, check multiple possible formats
      final singleByte = data[6];
      final littleEndian = data[6] | (data[7] << 8);
      final bigEndian = (data[6] << 8) | data[7];

      // Try to determine the correct value format based on type and reasonable ranges
      if (type == 0x0B) {
        // SpO2: values are typically 70-100
        // Try little endian first (most common for BLE)
        if (littleEndian >= 70 && littleEndian <= 100) {
          value = littleEndian;
        } else if (singleByte >= 70 && singleByte <= 100) {
          value = singleByte;
        } else if (bigEndian >= 70 && bigEndian <= 100) {
          value = bigEndian;
        } else {
          // If none match, try the most likely (little endian or single byte)
          value = (singleByte > 0 && singleByte < 200)
              ? singleByte
              : littleEndian;
        }
      } else {
        // For other types, use single byte if reasonable, otherwise little endian
        if (singleByte > 0 && singleByte <= 200) {
          value = singleByte;
        } else if (littleEndian > 0 && littleEndian <= 200) {
          value = littleEndian;
        } else {
          value = singleByte; // Default to single byte
        }
      }
    } else {
      debugPrint(
        'Packet too short: ${data.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ')}',
      );
      return;
    }

    // Map type byte to measurement type
    // Note: value is guaranteed to be non-null at this point due to the if/else structure above
    switch (type) {
      case 0x09: // Heart Rate (Vendor)
        measurementType = 'HR';
        if (value > 0 && value <= 250) {
          debugPrint('RECEIVE HR $value');
          _heartRates.add(value);
        }
        break;
      case 0x0A: // HRV
        measurementType = 'HRV';
        if (value > 0 && value <= 200) {
          debugPrint('RECEIVE HRV $value');
          _hrv.add(value);
        }
        break;
      case 0x0E: // Stress
        measurementType = 'Stress';
        if (value > 0 && value <= 100) {
          debugPrint('RECEIVE Stress $value');
          _stress.add(value);
        }
        break;
      case 0x0B: // SpO2
        measurementType = 'SpO2';
        if (value > 0 && value <= 100) {
          debugPrint('RECEIVE SpO2 $value');
          _spo2.add(value);
        } else {
          // Try alternative parsing for SpO2 if standard didn't work
          debugPrint(
            'SpO2 parsing failed (value=$value), trying alternatives...',
          );
          if (packetLength >= 8) {
            // Try value at different positions
            for (int i = 6; i < packetLength && i < 8; i++) {
              final altValue = data[i];
              if (altValue >= 70 && altValue <= 100) {
                debugPrint('RECEIVE SpO2 $altValue (alternative parsing)');
                _spo2.add(altValue);
                break;
              }
            }
          }
        }
        break;
      default:
        measurementType = 'Unknown(${type.toRadixString(16)})';
        debugPrint(
          'RECEIVE $measurementType value=$value packet=${data.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ')}',
        );
        // Check if this might be an SpO2 packet with different type byte
        // SpO2 values are typically 70-100, check all bytes
        for (int i = 0; i < data.length; i++) {
          if (data[i] >= 70 && data[i] <= 100) {
            debugPrint('  -> Possible SpO2 value found at byte $i: ${data[i]}');
            // Don't auto-add, just log for now
          }
        }
    }
  }

  void _parseTemperatureHistory(List<int> data) {
    // Temperature history response format: FD DA 10 98 02 16 00 [PAGE] [DATA...]
    // Data starts at byte 8 (after header and page number)
    if (data.length < 8) return;

    final page = data[7];
    debugPrint('RECEIVE Temperature History Page $page (${data.length} bytes)');

    // Extract temperature data (skip header: FD DA 10 98 02 16 00 [PAGE])
    // Temperature values are stored as little-endian 16-bit integers (0x6401 = 356 = 35.6°C)
    final dataStart = 8;
    final temperatures = <double>[];
    final allRawValues = <int>[];

    for (int i = dataStart; i < data.length - 1; i += 2) {
      if (i + 1 < data.length) {
        // Little-endian 16-bit value
        final rawValue = data[i] | (data[i + 1] << 8);
        allRawValues.add(rawValue);

        if (rawValue > 0 && rawValue < 1000) {
          // Convert from raw value to temperature (e.g., 356 = 35.6°C)
          final temp = rawValue / 10.0;
          temperatures.add(temp);
        }
      }
    }

    // Print all temperature values to console
    if (temperatures.isNotEmpty) {
      debugPrint(
        'RECEIVE Temperature History Page $page: ${temperatures.length} valid values',
      );
      debugPrint('All temperature values (Page $page):');
      for (int i = 0; i < temperatures.length; i++) {
        debugPrint('  [$i] ${temperatures[i].toStringAsFixed(1)}°C');
      }
      // Also print raw values for debugging
      debugPrint('Raw values (first 20): ${allRawValues.take(20).join(", ")}');
    } else {
      debugPrint(
        'RECEIVE Temperature History Page $page: No valid temperatures found',
      );
      debugPrint('Raw values (first 20): ${allRawValues.take(20).join(", ")}');
    }

    // Emit the temperatures even if empty, so UI can handle it
    _temperatureHistory.add(temperatures);
  }

  void _parseDeviceSettings(List<int> data) {
    // Device settings response format: FD DA 10 09 05 00 [COLOR] [SIZE] [TYPE]
    // Last three bytes: color (01=silver, other=gold), size, type
    // Example response: FD DA 10 09 05 00 01 09 00
    //                   Color=01 (silver), Size=09 (9), Type=00 (0)

    debugPrint('_parseDeviceSettings called with ${data.length} bytes');

    if (data.length < 9) {
      debugPrint(
        'RECEIVE Device Settings: Packet too short (${data.length} bytes, expected at least 9)',
      );
      // Print what we have
      final hex = data
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join(' ');
      debugPrint('RECEIVE Device Settings: Received: $hex');
      return;
    }

    // Print full packet for debugging
    final hex = data.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
    debugPrint('RECEIVE Device Settings: Full packet: $hex');
    debugPrint('RECEIVE Device Settings: Packet length: ${data.length}');

    // Print all bytes for debugging
    for (int i = 0; i < data.length && i < 12; i++) {
      debugPrint(
        '  data[$i] = 0x${data[i].toRadixString(16).padLeft(2, '0')} (${data[i]})',
      );
    }

    // Verify it's the correct format (should already be verified by caller, but double-check)
    if (data[0] != 0xFD ||
        data[1] != 0xDA ||
        data[2] != 0x10 ||
        data[3] != 0x09 ||
        data[4] != 0x05 ||
        data[5] != 0x00) {
      debugPrint('RECEIVE Device Settings: Invalid packet format');
      return;
    }

    // Extract color, size, type from bytes 6, 7, 8
    final colorByte = data.length > 6 ? data[6] : 0;
    final sizeByte = data.length > 7 ? data[7] : 0;
    final typeByte = data.length > 8 ? data[8] : 0;

    debugPrint('RECEIVE Device Settings: Extracting from bytes 6, 7, 8');
    debugPrint(
      'RECEIVE Device Settings: Color byte: 0x${colorByte.toRadixString(16).padLeft(2, '0')} ($colorByte)',
    );
    debugPrint(
      'RECEIVE Device Settings: Size byte: 0x${sizeByte.toRadixString(16).padLeft(2, '0')} ($sizeByte)',
    );
    debugPrint(
      'RECEIVE Device Settings: Type byte: 0x${typeByte.toRadixString(16).padLeft(2, '0')} ($typeByte)',
    );

    final settings = <String, dynamic>{
      'color': colorByte == 0x01 ? 'silver' : 'gold',
      'size': sizeByte,
      'type': typeByte,
    };

    debugPrint(
      'RECEIVE Device Settings: Parsed - Color: ${settings['color']}, Size: ${settings['size']}, Type: ${settings['type']}',
    );
    _deviceSettings.add(settings);
  }

  Future<void> _bindHeartRate(BluetoothCharacteristic characteristic) async {
    await characteristic.setNotifyValue(true);
    characteristic.onValueReceived.listen((data) {
      final bpm = _parseHeartRate(data);
      if (bpm != null) _heartRates.add(bpm);
    });
  }

  int? _parseHeartRate(List<int> data) {
    if (data.isEmpty) return null;
    final flags = data[0];
    final isUint16 = (flags & 0x01) == 0x01;
    if (isUint16 && data.length >= 3) {
      return (data[2] << 8) + data[1];
    }
    if (!isUint16 && data.length >= 2) {
      return data[1];
    }
    return null;
  }

  Future<int?> readBatteryLevel() async {
    if (_batteryChar == null) {
      debugPrint('Battery characteristic not found');
      return null;
    }
    debugPrint(
      'Reading battery from characteristic: ${_batteryChar!.characteristicUuid}',
    );
    try {
      final value = await _batteryChar!.read();
      final hex = value
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join(' ');
      debugPrint('Battery read response: [$hex]');
      if (value.isNotEmpty) {
        final batteryLevel = value.first;
        debugPrint(
          'Battery level: $batteryLevel% (0x${batteryLevel.toRadixString(16)})',
        );
        return batteryLevel;
      }
      return null;
    } catch (e) {
      debugPrint('Error reading battery: $e');
      return null;
    }
  }

  Future<void> sendCommand(List<int> payload) async {
    if (_controlChar == null) {
      throw StateError('Control characteristic not discovered yet');
    }
    // Print the request bytes
    final hex = payload
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join(' ');
    debugPrint('SEND REQUEST: $hex');
    await _controlChar!.write(
      payload,
      withoutResponse: _controlChar!.properties.writeWithoutResponse,
    );
  }

  Future<void> startHeartRate() => sendCommand(NovaRingCommands.startHeartRate);
  Future<void> stopHeartRate() => sendCommand(NovaRingCommands.stopHeartRate);

  Future<void> startHrv() => sendCommand(NovaRingCommands.startHrv);
  Future<void> stopHrv() => sendCommand(NovaRingCommands.stopHrv);

  Future<void> startStress() => sendCommand(NovaRingCommands.startStress);
  Future<void> stopStress() => sendCommand(NovaRingCommands.stopStress);

  Future<void> startBloodOxygen() async {
    await sendCommand(NovaRingCommands.startBloodOxygen);
    // Start polling for SpO2 result after measurement completes (typically 30-60 seconds)
    _startSpo2Polling();
  }

  Future<void> stopBloodOxygen() async {
    _stopSpo2Polling();
    await sendCommand(NovaRingCommands.stopBloodOxygen);
  }

  // Temperature commands
  Future<void> enableTimingTemp() async {
    await sendCommand(NovaRingCommands.enableTimingTemp);
  }

  Future<void> disableTimingTemp() async {
    await sendCommand(NovaRingCommands.disableTimingTemp);
  }

  Future<void> queryTimingTempState() async {
    await sendCommand(NovaRingCommands.queryTimingTempState);
  }

  Future<void> queryHistoryTemp() async {
    debugPrint('SEND: queryHistoryTemp() - Querying all 4 pages');
    _tempHistoryBuffer.clear();

    // Query all 4 pages (0x00, 0x01, 0x02, 0x03)
    for (int page = 0; page < 4; page++) {
      await sendCommand(NovaRingCommands.queryHistoryTempPage(page));
      // Wait a bit between requests to allow response processing
      await Future.delayed(const Duration(milliseconds: 500));
    }
  }

  Future<void> querySettingInfo() async {
    await sendCommand(NovaRingCommands.querySettingInfo);
  }

  void _startSpo2Polling() {
    _stopSpo2Polling(); // Stop any existing polling
    debugPrint('Starting SpO2 polling (will timeout after 2 minutes)...');
    _spo2PollTimer = Timer.periodic(const Duration(seconds: 2), (timer) async {
      debugPrint('Polling for SpO2 data...');
      // Try reading from all notify characteristics that support read
      for (final char in _allNotifyCharacteristics) {
        if (char.properties.read) {
          try {
            final data = await char.read();
            if (data.isNotEmpty) {
              final hex = data
                  .map((b) => b.toRadixString(16).padLeft(2, '0'))
                  .join(' ');
              debugPrint('READ SpO2 from ${char.characteristicUuid}: [$hex]');
              _rawPackets.add(List<int>.from(data));
              _parseVendorPacket(data);
            }
          } catch (e) {
            debugPrint('Error reading from ${char.characteristicUuid}: $e');
          }
        }
      }
    });

    // Stop polling after 2 minutes (SpO2 measurement typically takes 30-60 seconds)
    _spo2PollTimeout = Timer(const Duration(minutes: 2), () {
      debugPrint('SpO2 polling timeout reached, stopping...');
      _stopSpo2Polling();
    });
  }

  void _stopSpo2Polling() {
    _spo2PollTimer?.cancel();
    _spo2PollTimer = null;
    _spo2PollTimeout?.cancel();
    _spo2PollTimeout = null;
    debugPrint('Stopped SpO2 polling');
  }

  Future<void> dispose() async {
    _stopSpo2Polling();
    await stopScan();
    await disconnect();
    await _rawPackets.close();
    await _heartRates.close();
    await _hrv.close();
    await _stress.close();
    await _spo2.close();
    await _connectionStates.close();
    await _temperatureTimingState.close();
    await _temperatureHistory.close();
    await _deviceSettings.close();
  }
}
