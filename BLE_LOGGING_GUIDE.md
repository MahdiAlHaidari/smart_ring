# Capturing Raw Bluetooth BLE Data (TX/RX)

This guide explains how to capture the actual raw Bluetooth Low Energy (BLE) data - the characteristic UUIDs and byte arrays being sent and received.

## Why You Need HCI Logging

The `com.crrepa.ble` SDK abstracts away the low-level BLE operations. The actual Bluetooth characteristic UUIDs and raw byte data (TX/RX) are not exposed through the SDK's API. To capture this raw data, you need to use Android's built-in HCI (Host Controller Interface) logging.

## Method 1: Android HCI Logging (Recommended)

This captures all Bluetooth traffic at the HCI level, including:
- BLE characteristic UUIDs
- Raw byte arrays (TX/RX)
- Connection events
- All BLE operations

### Steps:

1. **Enable Developer Options on your Android device:**
   - Go to Settings → About Phone
   - Tap "Build Number" 7 times
   - Developer options will be enabled

2. **Enable Bluetooth HCI Snoop Log:**
   - Go to Settings → Developer Options
   - Find "Enable Bluetooth HCI snoop log" or "Bluetooth HCI snoop log"
   - Toggle it ON

3. **Run your app and perform the operations you want to capture**

4. **Retrieve the log file:**
   ```bash
   # The log file is stored at:
   adb pull /sdcard/btsnoop_hci.log
   
   # Or on newer Android versions:
   adb pull /data/misc/bluetooth/logs/btsnoop_hci.log
   ```

5. **Analyze the log file:**
   - Use **Wireshark** (free, cross-platform) to open and analyze the `.log` file
   - Wireshark can decode BLE packets and show:
     - Characteristic UUIDs
     - Read/Write operations
     - Raw byte data
     - Connection parameters
     - Advertisement data

### Wireshark Setup:

1. Download Wireshark: https://www.wireshark.org/
2. Install it
3. Open the `btsnoop_hci.log` file in Wireshark
4. Use filter: `btle` to see only BLE traffic
5. Look for:
   - `ATT` (Attribute Protocol) packets for characteristic reads/writes
   - `GATT` operations
   - Characteristic UUIDs in the packet details

## Method 2: Using nRF Connect (Alternative)

If you want to see BLE characteristics in real-time without HCI logging:

1. Install **nRF Connect** app from Google Play Store
2. Connect to your smart ring device
3. Browse services and characteristics
4. You can see:
   - Service UUIDs
   - Characteristic UUIDs
   - Read/Write/Notify properties
   - Current values

However, this won't capture the actual communication flow - just the available characteristics.

## Method 3: BLE Sniffer Hardware

For the most detailed analysis, you can use dedicated BLE sniffer hardware:
- **nRF Sniffer** (Nordic Semiconductor)
- **CC2540 USB Dongle** with sniffer firmware
- **Ubertooth One**

These capture BLE traffic at the radio level, independent of the phone.

## What You'll See in HCI Logs

The HCI log will show:
- **TX (Transmit)**: Data sent from phone to ring
  - Write requests to characteristics
  - Read requests
  - Connection parameters
  - MTU exchange

- **RX (Receive)**: Data received from ring to phone
  - Characteristic notifications
  - Read responses
  - Connection events
  - Advertisement data

## Example: Finding Temperature Characteristic

1. Enable HCI logging
2. Run your app and start a temperature measurement
3. Stop logging
4. Open `btsnoop_hci.log` in Wireshark
5. Filter: `btle.att.handle` or search for write operations
6. Look for the characteristic UUID that's being written to when you call `enableTimingTemp()`
7. Look for notifications coming back with temperature data

## Troubleshooting

- **Can't find the log file?** Try:
  ```bash
  adb shell find /sdcard -name "*btsnoop*" 2>/dev/null
  adb shell find /data/misc/bluetooth -name "*btsnoop*" 2>/dev/null
  ```

- **Log file is empty?** Make sure:
  - Developer options are enabled
  - HCI snoop log is enabled
  - You've performed BLE operations after enabling it
  - You have proper permissions (may need root on some devices)

- **Wireshark can't open the file?** Make sure the file extension is `.log` or rename it to `.pcap`

## Notes

- HCI logging captures ALL Bluetooth traffic on the device, not just your app
- The log files can be large (several MB per minute of activity)
- Some devices may require root access to retrieve logs from `/data/misc/bluetooth/`
- HCI logging may impact Bluetooth performance slightly










