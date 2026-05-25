import 'dart:io';

import 'package:flutter/services.dart';

class DeviceReadiness {
  final bool isAndroid;
  final int sdkInt;
  final bool permissionsGranted;
  final bool bluetoothEnabled;
  final bool wifiEnabled;
  final bool locationEnabled;
  final List<String> missingPermissions;

  const DeviceReadiness({
    required this.isAndroid,
    required this.sdkInt,
    required this.permissionsGranted,
    required this.bluetoothEnabled,
    required this.wifiEnabled,
    required this.locationEnabled,
    required this.missingPermissions,
  });

  bool get canUseNearby =>
      !isAndroid ||
      (permissionsGranted &&
          bluetoothEnabled &&
          wifiEnabled &&
          locationEnabled);

  bool get canUseLocalNetwork => !isAndroid || wifiEnabled;

  bool get readyForMesh => canUseLocalNetwork && canUseNearby;

  List<String> get blockingLabels {
    final labels = <String>[];
    if (!permissionsGranted) labels.add('Разрешения');
    if (!bluetoothEnabled) labels.add('Bluetooth');
    if (!wifiEnabled) labels.add('Wi-Fi');
    if (!locationEnabled) labels.add('Геолокация');
    return labels;
  }

  factory DeviceReadiness.fromMap(Map<dynamic, dynamic> map) {
    return DeviceReadiness(
      isAndroid: map['isAndroid'] == true,
      sdkInt: map['sdkInt'] as int? ?? 0,
      permissionsGranted: map['permissionsGranted'] == true,
      bluetoothEnabled: map['bluetoothEnabled'] == true,
      wifiEnabled: map['wifiEnabled'] == true,
      locationEnabled: map['locationEnabled'] == true,
      missingPermissions: List<String>.from(
        map['missingPermissions'] as List? ?? const [],
      ),
    );
  }

  static DeviceReadiness unsupportedPlatform() => const DeviceReadiness(
        isAndroid: false,
        sdkInt: 0,
        permissionsGranted: true,
        bluetoothEnabled: true,
        wifiEnabled: true,
        locationEnabled: true,
        missingPermissions: [],
      );
}

class DeviceReadinessService {
  static const _channel = MethodChannel('tactical_messanger/device_readiness');

  Future<DeviceReadiness> getStatus() async {
    if (!Platform.isAndroid) return DeviceReadiness.unsupportedPlatform();
    final status = await _channel.invokeMapMethod<String, dynamic>('getStatus');
    return DeviceReadiness.fromMap(status ?? const {});
  }

  Future<DeviceReadiness> requestPermissions() async {
    if (!Platform.isAndroid) return DeviceReadiness.unsupportedPlatform();
    final status =
        await _channel.invokeMapMethod<String, dynamic>('requestPermissions');
    return DeviceReadiness.fromMap(status ?? const {});
  }

  Future<void> openBluetoothSettings() =>
      _channel.invokeMethod('openBluetoothSettings');

  Future<void> openWifiSettings() => _channel.invokeMethod('openWifiSettings');

  Future<void> openLocationSettings() =>
      _channel.invokeMethod('openLocationSettings');

  Future<void> openAppSettings() => _channel.invokeMethod('openAppSettings');
}
