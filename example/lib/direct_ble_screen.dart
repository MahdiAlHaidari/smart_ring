import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'ble/novaring_ble_client.dart';

class DirectBleScreen extends StatefulWidget {
  const DirectBleScreen({super.key});

  @override
  State<DirectBleScreen> createState() => _DirectBleScreenState();
}

class _DirectBleScreenState extends State<DirectBleScreen> {
  final _client = NovaRingBleClient();

  bool _isScanning = false;
  bool _isBusy = false;
  List<ScanResult> _scanResults = const [];
  BluetoothConnectionState _connectionState =
      BluetoothConnectionState.disconnected;

  int? _batteryLevel;
  int? _heartRate;
  int? _hrv;
  int? _stress;
  int? _spo2;
  bool? _tempTimingEnabled;
  double? _lastTemperature;
  Map<String, dynamic>? _deviceSettings;
  final List<String> _rawPackets = [];

  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<int>? _heartRateSub;
  StreamSubscription<int>? _hrvSub;
  StreamSubscription<int>? _stressSub;
  StreamSubscription<int>? _spo2Sub;
  StreamSubscription<List<int>>? _rawSub;
  StreamSubscription<bool>? _tempTimingStateSub;
  StreamSubscription<List<double>>? _tempHistorySub;
  StreamSubscription<Map<String, dynamic>>? _deviceSettingsSub;

  @override
  void initState() {
    super.initState();
    _listenToStreams();
  }

  void _listenToStreams() {
    _scanSub = _client.scanResults.listen((results) {
      setState(() => _scanResults = results);
    });

    _connSub = _client.connectionStateStream.listen((state) {
      setState(() => _connectionState = state);
    });

    _heartRateSub = _client.heartRateStream.listen((bpm) {
      setState(() => _heartRate = bpm);
    });

    _hrvSub = _client.hrvStream.listen((val) {
      setState(() => _hrv = val);
    });

    _stressSub = _client.stressStream.listen((val) {
      setState(() => _stress = val);
    });

    _spo2Sub = _client.spo2Stream.listen((val) {
      setState(() => _spo2 = val);
    });

    _rawSub = _client.rawPacketStream.listen((packet) {
      setState(() {
        final hex =
            packet.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
        _rawPackets.insert(0, '${DateTime.now().toIso8601String()}  [$hex]');
        if (_rawPackets.length > 50) _rawPackets.removeLast();
      });
    });

    _tempTimingStateSub = _client.temperatureTimingStateStream.listen((enabled) {
      setState(() => _tempTimingEnabled = enabled);
    });

    _tempHistorySub = _client.temperatureHistoryStream.listen((temperatures) {
      setState(() {
        // Get the last non-null temperature value
        for (var temp in temperatures.reversed) {
          if (temp > 0 && temp < 50) {
            _lastTemperature = temp;
            break;
          }
        }
      });
    });

    _deviceSettingsSub = _client.deviceSettingsStream.listen((settings) {
      setState(() => _deviceSettings = settings);
    });
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    _connSub?.cancel();
    _heartRateSub?.cancel();
    _hrvSub?.cancel();
    _stressSub?.cancel();
    _spo2Sub?.cancel();
    _rawSub?.cancel();
    _tempTimingStateSub?.cancel();
    _tempHistorySub?.cancel();
    _deviceSettingsSub?.cancel();
    _client.dispose();
    super.dispose();
  }

  Future<void> _startScan() async {
    setState(() => _isScanning = true);
    try {
      await _client.startScan();
    } catch (e) {
      if (mounted) _showSnack('Scan failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _connect(ScanResult result) async {
    setState(() => _isBusy = true);
    try {
      await _client.connectToDevice(result.device);
      _showSnack('Connecting to ${result.device.platformName}');
    } catch (e) {
      _showSnack('Connect failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _readBattery() async {
    setState(() => _isBusy = true);
    try {
      final level = await _client.readBatteryLevel();
      setState(() => _batteryLevel = level);
      _showSnack(
        level != null ? 'Battery: $level%' : 'Battery characteristic missing',
      );
    } catch (e) {
      _showSnack('Battery read failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _startHeartRate() async {
    await _sendCommand(_client.startHeartRate, 'Heart rate start');
  }

  Future<void> _stopHeartRate() async {
    await _sendCommand(_client.stopHeartRate, 'Heart rate stop');
  }

  Future<void> _startHrv() async {
    await _sendCommand(_client.startHrv, 'HRV start');
  }

  Future<void> _stopHrv() async {
    await _sendCommand(_client.stopHrv, 'HRV stop');
  }

  Future<void> _startStress() async {
    await _sendCommand(_client.startStress, 'Stress start');
  }

  Future<void> _stopStress() async {
    await _sendCommand(_client.stopStress, 'Stress stop');
  }

  Future<void> _startBloodOxygen() async {
    await _sendCommand(_client.startBloodOxygen, 'SpO₂ start');
  }

  Future<void> _stopBloodOxygen() async {
    await _sendCommand(_client.stopBloodOxygen, 'SpO₂ stop');
  }

  Future<void> _enableTimingTemp() async {
    await _sendCommand(_client.enableTimingTemp, 'Enable timing temp');
  }

  Future<void> _disableTimingTemp() async {
    await _sendCommand(_client.disableTimingTemp, 'Disable timing temp');
  }

  Future<void> _queryTimingTempState() async {
    await _sendCommand(_client.queryTimingTempState, 'Query timing temp state');
  }

  Future<void> _queryHistoryTemp() async {
    setState(() => _isBusy = true);
    try {
      await _client.queryHistoryTemp();
      _showSnack('Querying temperature history...');
    } catch (e) {
      _showSnack('Query history failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _queryDeviceInfo() async {
    await _sendCommand(_client.querySettingInfo, 'Query device info');
  }

  Future<void> _sendCommand(
    Future<void> Function() action,
    String label,
  ) async {
    setState(() => _isBusy = true);
    try {
      await action();
      _showSnack('$label sent');
    } catch (e) {
      _showSnack('$label failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Direct BLE (flutter_blue_plus)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Scan',
            onPressed: _isScanning ? null : _startScan,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStatusCard(),
            const SizedBox(height: 12),
            _buildScanSection(),
            const SizedBox(height: 12),
            _buildActions(),
            const SizedBox(height: 12),
            _buildDataSection(),
            const SizedBox(height: 12),
            _buildTemperatureSection(),
            const SizedBox(height: 12),
            _buildDeviceInfoSection(),
            const SizedBox(height: 12),
            _buildRawPackets(),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Connection',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_connectionState.name),
                if (_isBusy)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            if (_batteryLevel != null) ...[
              const SizedBox(height: 8),
              Text('Battery: $_batteryLevel%'),
            ],
            if (_heartRate != null) ...[
              const SizedBox(height: 8),
              Text('Heart rate: $_heartRate BPM'),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildScanSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Scan',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                ElevatedButton.icon(
                  onPressed: _isScanning ? null : _startScan,
                  icon: const Icon(Icons.search),
                  label: Text(_isScanning ? 'Scanning...' : 'Start Scan'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_scanResults.isEmpty)
              const Text('No devices yet')
            else
              ..._scanResults.map((r) => ListTile(
                    leading: const Icon(Icons.watch),
                    title: Text(
                      r.device.platformName.isNotEmpty
                          ? r.device.platformName
                          : 'Unknown',
                    ),
                    subtitle: Text(r.device.remoteId.str),
                    trailing: ElevatedButton(
                      onPressed: _isBusy ? null : () => _connect(r),
                      child: const Text('Connect'),
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _buildActions() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Actions',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton(
                  onPressed: _isBusy ? null : _readBattery,
                  child: const Text('Battery'),
                ),
                ElevatedButton(
                  onPressed: _isBusy ? null : _startHeartRate,
                  child: const Text('Start HR'),
                ),
                ElevatedButton(
                  onPressed: _isBusy ? null : _stopHeartRate,
                  child: const Text('Stop HR'),
                ),
                ElevatedButton(
                  onPressed: _isBusy ? null : _startHrv,
                  child: const Text('Start HRV'),
                ),
                ElevatedButton(
                  onPressed: _isBusy ? null : _stopHrv,
                  child: const Text('Stop HRV'),
                ),
                ElevatedButton(
                  onPressed: _isBusy ? null : _startStress,
                  child: const Text('Start Stress'),
                ),
                ElevatedButton(
                  onPressed: _isBusy ? null : _stopStress,
                  child: const Text('Stop Stress'),
                ),
                ElevatedButton(
                  onPressed: _isBusy ? null : _startBloodOxygen,
                  child: const Text('Start SpO₂'),
                ),
                ElevatedButton(
                  onPressed: _isBusy ? null : _stopBloodOxygen,
                  child: const Text('Stop SpO₂'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDataSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Live Data',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('Heart rate: ${_heartRate ?? '--'} BPM'),
            Text('HRV: ${_hrv ?? '--'}'),
            Text('Stress: ${_stress ?? '--'}'),
            Text('SpO₂: ${_spo2 ?? '--'} %'),
            Text('Battery: ${_batteryLevel ?? '--'} %'),
          ],
        ),
      ),
    );
  }

  Widget _buildTemperatureSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Temperature',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (_tempTimingEnabled != null)
              Text(
                'Timing: ${_tempTimingEnabled! ? "Enabled" : "Disabled"}',
              ),
            if (_lastTemperature != null)
              Text(
                'Last Temperature: ${_lastTemperature!.toStringAsFixed(1)}°C',
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton(
                  onPressed: _isBusy ? null : _enableTimingTemp,
                  child: const Text('Enable Timing'),
                ),
                ElevatedButton(
                  onPressed: _isBusy ? null : _disableTimingTemp,
                  child: const Text('Disable Timing'),
                ),
                ElevatedButton(
                  onPressed: _isBusy ? null : _queryTimingTempState,
                  child: const Text('Get Status'),
                ),
                ElevatedButton(
                  onPressed: _isBusy ? null : _queryHistoryTemp,
                  child: const Text('Get History'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceInfoSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Device Info',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                ElevatedButton(
                  onPressed: _isBusy ? null : _queryDeviceInfo,
                  child: const Text('Get Info'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_deviceSettings != null) ...[
              Text('Color: ${_deviceSettings!['color'] ?? '--'}'),
              Text('Size: ${_deviceSettings!['size'] ?? '--'}'),
              Text('Type: ${_deviceSettings!['type'] ?? '--'}'),
            ] else
              const Text('No device info available'),
          ],
        ),
      ),
    );
  }

  Widget _buildRawPackets() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Raw packets (notifications)',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 200,
              child: ListView.builder(
                itemCount: _rawPackets.length,
                itemBuilder: (context, index) => Text(
                  _rawPackets[index],
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
