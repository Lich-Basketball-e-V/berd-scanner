import 'dart:convert';

import 'package:http/http.dart' as http;

class ScannerApiException implements Exception {
  ScannerApiException(this.message, {this.status = 0});
  final String message;
  final int status;
  @override
  String toString() => message;
}

class ScannerApi {
  ScannerApi(this.baseUrl);

  final String baseUrl;

  Uri _uri(String path) {
    final root = baseUrl.replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$root$path');
  }

  Future<String> pair(String rawCode) async {
    final res = await http.post(
      _uri('/api/booking-scanner/pair'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({'code': rawCode}),
    );
    Map<String, dynamic> json;
    try {
      json = jsonDecode(res.body) as Map<String, dynamic>;
    } on FormatException {
      throw ScannerApiException('Ungültige Server-Antwort', status: res.statusCode);
    }
    if (res.statusCode < 200 || res.statusCode >= 300 || json['ok'] != true) {
      throw ScannerApiException(
        (json['error'] ?? json['message'] ?? 'Koppeln fehlgeschlagen').toString(),
        status: res.statusCode,
      );
    }
    final token = json['device_token']?.toString() ?? '';
    if (token.isEmpty) {
      throw ScannerApiException('Kein Geräte-Token erhalten');
    }
    return token;
  }

  Future<AccessSession> session(String deviceToken) async {
    final res = await http.get(
      _uri('/api/booking-scanner/session'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $deviceToken',
      },
    );
    return _parseAccessJson(res);
  }

  Future<AccessSession> unlock(String deviceToken, String accessCode) async {
    final res = await http.post(
      _uri('/api/booking-scanner/unlock'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $deviceToken',
      },
      body: jsonEncode({
        'access_code': accessCode,
        'code': accessCode,
      }),
    );
    return _parseAccessJson(res);
  }

  AccessSession _parseAccessJson(http.Response res) {
    Map<String, dynamic> json;
    try {
      json = jsonDecode(res.body) as Map<String, dynamic>;
    } on FormatException {
      throw ScannerApiException('Ungültige Server-Antwort', status: res.statusCode);
    }
    if (res.statusCode == 401 || res.statusCode == 403) {
      throw ScannerApiException(
        (json['error'] ?? json['message'] ?? 'Zugang verweigert').toString(),
        status: res.statusCode,
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300 || json['ok'] != true) {
      throw ScannerApiException(
        (json['error'] ?? json['message'] ?? 'Anfrage fehlgeschlagen').toString(),
        status: res.statusCode,
      );
    }
    return AccessSession.fromJson(json);
  }

  Future<VerifyResult> verify(String deviceToken, String rawCode) async {
    final res = await http.post(
      _uri('/api/booking-scanner/verify'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $deviceToken',
      },
      body: jsonEncode({
        'token': rawCode,
        'payload': rawCode,
        'scan': rawCode,
        'redeem': true,
      }),
    );
    Map<String, dynamic> json;
    try {
      json = jsonDecode(res.body) as Map<String, dynamic>;
    } on FormatException {
      throw ScannerApiException('Ungültige Server-Antwort', status: res.statusCode);
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ScannerApiException(
        (json['error'] ?? json['message'] ?? 'Prüfung fehlgeschlagen').toString(),
        status: res.statusCode,
      );
    }
    return VerifyResult.fromJson(json);
  }
}

class AccessSession {
  AccessSession({
    required this.unlocked,
    required this.requiresCode,
    this.unlockedUntil,
    this.ttlHours = 12,
  });

  final bool unlocked;
  final bool requiresCode;
  final DateTime? unlockedUntil;
  final int ttlHours;

  factory AccessSession.fromJson(Map<String, dynamic> json) {
    final untilRaw = json['unlocked_until']?.toString();
    return AccessSession(
      unlocked: json['unlocked'] == true,
      requiresCode: json['requires_code'] == true,
      unlockedUntil: untilRaw != null && untilRaw.isNotEmpty
          ? DateTime.tryParse(untilRaw)
          : null,
      ttlHours: (json['ttl_hours'] is num) ? (json['ttl_hours'] as num).toInt() : 12,
    );
  }
}

class VerifyResult {
  VerifyResult({
    required this.valid,
    required this.ok,
    required this.message,
    this.booking,
    this.redeemed = false,
    this.alreadyRedeemed = false,
    this.checkedInAt,
  });

  final bool valid;
  final bool ok;
  final String message;
  final Map<String, dynamic>? booking;
  final bool redeemed;
  final bool alreadyRedeemed;
  final String? checkedInAt;

  factory VerifyResult.fromJson(Map<String, dynamic> json) {
    return VerifyResult(
      valid: json['valid'] == true,
      ok: json['ok'] == true,
      message: json['message']?.toString() ?? '',
      booking: json['booking'] is Map<String, dynamic>
          ? json['booking'] as Map<String, dynamic>
          : null,
      redeemed: json['redeemed'] == true,
      alreadyRedeemed: json['already_redeemed'] == true,
      checkedInAt: json['checked_in_at']?.toString(),
    );
  }

  bool get admissionGranted => valid && ok;
}