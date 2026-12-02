import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class TendaException implements Exception {
  final String message;
  const TendaException(this.message);
  @override
  String toString() => message;
}

String arError(Object e) {
  if (e is TendaException) return e.message;
  if (e is SocketException) {
    return 'مفيش اتصال بالراوتر. اتأكد إن الموبايل على شبكة الواي فاي بتاعته (Tenda_7D4AF0).';
  }
  if (e is TimeoutException) return 'الراوتر مش بيرد — استنى شوية وحاول تاني.';
  if (e is FormatException) {
    return 'رد الراوتر مش متوقع — ممكن يكون إصدار برنامج مختلف عن AC5. ابعت رسالة الخطأ دي للمطور.';
  }
  if (e is http.ClientException) return 'مشكلة في الاتصال بالراوتر.';
  return 'حصل خطأ غير متوقع: $e';
}

class WifiBand {
  final String band;
  final String ssid;
  final String password;
  final bool enabled;
  final bool hidden;
  final String security;
  const WifiBand({
    required this.band,
    required this.ssid,
    required this.password,
    required this.enabled,
    required this.hidden,
    required this.security,
  });
  WifiBand copyWith({String? ssid, String? password, bool? enabled, bool? hidden}) => WifiBand(
        band: band,
        ssid: ssid ?? this.ssid,
        password: password ?? this.password,
        enabled: enabled ?? this.enabled,
        hidden: hidden ?? this.hidden,
        security: security,
      );
}

class GuestInfo {
  bool enabled;
  String ssid;
  String password;
  GuestInfo({required this.enabled, required this.ssid, required this.password});
}

class RouterDevice {
  final String id;
  final String mac;
  final String name;
  final String ip;
  final int upSpeed; // KB/s تقريبي
  final int downSpeed;
  final double totalUpMB;
  final double totalDownMB;
  final String band; // '2.4G' / '5G' / '' لو مش متوفر
  const RouterDevice({
    required this.id,
    required this.mac,
    required this.name,
    required this.ip,
    required this.upSpeed,
    required this.downSpeed,
    required this.totalUpMB,
    required this.totalDownMB,
    required this.band,
  });
  double get totalMB => totalUpMB + totalDownMB;
  double get totalGB => totalMB / 1024;
}

class UrlRule {
  final String mac;
  final String url;
  const UrlRule(this.mac, this.url);
}

class TendaClient {
  final String ip;
  final String username;
  final String password;
  String? _cookie;

  TendaClient(this.ip, this.username, this.password);

  Uri _u(String path) => Uri.http(ip, path);

  Map<String, String> get _headers => {
        'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
        'X-Requested-With': 'XMLHttpRequest',
        if (_cookie != null) 'Cookie': _cookie!,
      };

  void _grab(http.Response r) {
    final sc = r.headers['set-cookie'];
    if (sc != null && sc.isNotEmpty) _cookie = sc.split(';').first.trim();
  }

  Map<String, dynamic> _json(http.Response r) {
    if (r.statusCode != 200) {
      throw TendaException('الراوتر رد بخطأ (${r.statusCode}) — جرّب تسجيل الخروج والدخول تاني.');
    }
    final b = r.body.trim();
    final i = b.indexOf('{');
    if (i < 0) throw const FormatException('no-json');
    final j = json.decode(b.substring(i));
    if (j is! Map<String, dynamic>) throw const FormatException('bad-json');
    return j;
  }

  int _err(Map<String, dynamic> j) => int.tryParse('${j['errCode'] ?? j['errorCode'] ?? 0}') ?? 0;

  Future<http.Response> _post(String path, String body) async {
    final r = await http.post(_u(path), headers: _headers, body: body).timeout(const Duration(seconds: 12));
    _grab(r);
    return r;
  }

  Future<http.Response> _get(String path) async {
    final r = await http.get(_u(path), headers: _headers).timeout(const Duration(seconds: 12));
    _grab(r);
    return r;
  }

  Future<void> login() async {
    // واجهة تندا الحديثة (AC5): كلمة السر كنص عادي
    try {
      final r = await _post('/goform/SetLogin?module=login&action=auth',
          'username=${Uri.encodeComponent(username)}&password=${Uri.encodeComponent(password)}');
      if (_err(_json(r)) == 0) return;
    } catch (_) {}
    // نفس الواجهة لكن كلمة السر base64
    try {
      final r = await _post('/goform/SetLogin?module=login&action=auth',
          'username=${Uri.encodeComponent(username)}&password=${base64.encode(utf8.encode(password))}');
      if (_err(_json(r)) == 0) return;
    } catch (_) {}
    // الواجهة القديمة لبعض الموديلات
    try {
      final r = await _post('/LoginCheck',
          'Username=${Uri.encodeComponent(username)}&Password=${Uri.encodeComponent(password)}');
      if (r.statusCode == 200) return;
    } catch (_) {}
    throw const TendaException('فشل تسجيل الدخول — اتأكد من كلمة سر الراوتر (مش باسورد الواي فاي).');
  }

  Future<Map<String, dynamic>> getStatus() async => _json(await _get('/goform/GetSysStatus'));

  Future<List<WifiBand>> getWifi() async {
    final j = _json(await _get('/goform/GetWiFi'));
    final list = (j['wifiList'] as List?) ?? const [];
    if (list.isEmpty && _err(j) != 0) {
      throw const TendaException('قراءة إعدادات الواي فاي غير متاحة في إصدار الراوتر ده.');
    }
    return [
      for (final e in list)
        WifiBand(
          band: '${(e as Map)['wrlBand'] ?? ''}',
          ssid: '${e['ssid'] ?? ''}',
          password: '${e['wrlPassword'] ?? ''}',
          enabled: '${e['wrlEn'] ?? '1'}' == '1',
          hidden: '${e['hideSsid'] ?? '0'}' == '1',
          security: '${e['security'] ?? 'wpapsk'}',
        )
    ];
  }

  Future<void> setWifi(WifiBand b) async {
    final body = 'wrlBand=${Uri.encodeComponent(b.band)}'
        '&wrlEn=${b.enabled ? 1 : 0}'
        '&ssid=${Uri.encodeComponent(b.ssid)}'
        '&wrlPassword=${Uri.encodeComponent(b.password)}'
        '&security=${Uri.encodeComponent(b.security)}'
        '&hideSsid=${b.hidden ? 1 : 0}'
        '&wrlChannel=auto';
    if (_err(_json(await _post('/goform/SetWiFi', body))) != 0) {
      throw const TendaException('الراوتر رفض حفظ إعدادات الواي فاي.');
    }
  }

  Future<GuestInfo> getGuest() async {
    final j = _json(await _get('/goform/GetGuestWifi'));
    Map? g;
    final list = j['guestList'];
    if (list is List && list.isNotEmpty) g = list.first as Map;
    g ??= j;
    return GuestInfo(
      enabled: '${g!['guestEn'] ?? '0'}' == '1',
      ssid: '${g['guestSsid'] ?? ''}',
      password: '${g['guestPassword'] ?? ''}',
    );
  }

  Future<void> setGuest(GuestInfo g) async {
    final body = 'guestEn=${g.enabled ? 1 : 0}'
        '&guestSsid=${Uri.encodeComponent(g.ssid)}'
        '&guestPassword=${Uri.encodeComponent(g.password)}'
        '&guestTime=0';
    if (_err(_json(await _post('/goform/SetGuestWifi', body))) != 0) {
      throw const TendaException('الراوتر رفض حفظ إعدادات شبكة الضيوف.');
    }
  }

  Future<List<RouterDevice>> getDevices() async {
    final j = _json(await _post('/goform/GetListInfo', 'list=online'));
    final list = (j['onlineList'] as List?) ?? (j['deviceList'] as List?) ?? const [];
    if (list.isEmpty && _err(j) != 0) {
      throw const TendaException('تعذر جلب قائمة الأجهزة من الراوتر.');
    }
    return [
      for (final e in list)
        RouterDevice(
          id: '${(e as Map)['deviceId'] ?? e['id'] ?? ''}',
          mac: '${e['deviceMac'] ?? e['mac'] ?? ''}'.toUpperCase(),
          name: '${e['deviceName'] ?? e['remark'] ?? e['hostname'] ?? ''}',
          ip: '${e['deviceIp'] ?? e['ip'] ?? ''}',
          upSpeed: int.tryParse('${e['upSpeed'] ?? 0}') ?? 0,
          downSpeed: int.tryParse('${e['downSpeed'] ?? 0}') ?? 0,
          totalUpMB: (double.tryParse('${e['totalUp'] ?? 0}') ?? 0) / 1024,
          totalDownMB: (double.tryParse('${e['totalDown'] ?? 0}') ?? 0) / 1024,
          band: '${e['linkType'] ?? e['band'] ?? ''}',
        )
    ];
  }

  Future<List<String>> getBlacklist() async {
    final j = _json(await _get('/goform/GetBlackList'));
    final raw = j['blackList'] ?? j['blacklist'];
    if (raw is List) return [for (final e in raw) '$e'.toUpperCase()];
    if (raw is String && raw.trim().isNotEmpty) {
      return raw.split(',').map((e) => e.trim().toUpperCase()).where((e) => e.isNotEmpty).toList();
    }
    return [];
  }

  Future<void> setBlacklist(List<String> macs) async {
    final body = 'blackList=${macs.map(Uri.encodeComponent).join(',')}';
    if (_err(_json(await _post('/goform/SetBlackList', body))) != 0) {
      throw const TendaException('الراوتر رفض تحديث قائمة الحظر.');
    }
  }

  Future<void> reboot() async {
    try {
      _json(await _post('/goform/SysToolReboot', 'module=systool&action=reboot'));
    } catch (_) {
      await _post('/goform/SysToolReboot', '');
    }
  }

  Future<void> renameDevice(String deviceId, String name) async {
    if (deviceId.isEmpty) return;
    final j = _json(await _post('/goform/SetDeviceName',
        'deviceId=${Uri.encodeComponent(deviceId)}&remark=${Uri.encodeComponent(name)}'));
    if (_err(j) != 0) {
      throw const TendaException('تغيير الاسم على الراوتر غير مدعوم في الإصدار ده (هيفضل ظاهر في التطبيق بس).');
    }
  }

  Future<List<UrlRule>> getUrlRules() async {
    try {
      final j = _json(await _get('/goform/GetParentalRule'));
      final list = (j['rulesList'] as List?) ??
          (j['parentalList'] as List?) ??
          (j['list'] as List?) ??
          const [];
      final rules = <UrlRule>[];
      for (final e in list) {
        final m = e as Map;
        final mac = '${m['deviceMac'] ?? m['mac'] ?? ''}'.toUpperCase();
        if (mac.isEmpty) continue;
        final raw = '${m['blackUrl'] ?? m['limitUrl'] ?? m['urlBlackList'] ?? m['urls'] ?? ''}';
        for (final u in raw.split(RegExp(r'[,;\s]+'))) {
          if (u.isNotEmpty) rules.add(UrlRule(mac, u));
        }
      }
      return rules;
    } catch (_) {
      throw const TendaException('حظر المواقع (الرقابة الأبوية) غير متاح في إصدار الراوتر ده.');
    }
  }

  Future<void> setUrlRules(List<UrlRule> rules) async {
    final byMac = <String, List<String>>{};
    for (final r in rules) {
      byMac.putIfAbsent(r.mac.toUpperCase(), () => []).add(r.url);
    }
    final parts = <String>[];
    byMac.forEach((mac, urls) {
      parts.add('mac=${Uri.encodeComponent(mac)}');
      parts.add('urlBlackList=${urls.map(Uri.encodeComponent).join('%2C')}');
      parts.add('urlEnable=1');
    });
    if (_err(_json(await _post('/goform/SetParentalRule', parts.join('&')))) != 0) {
      throw const TendaException('الراوتر رفض حفظ قواعد المواقع.');
    }
  }
}
