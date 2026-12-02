import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import 'tenda_client.dart';

class LimitInfo {
  double limitGB;
  double baseMB;
  bool exceeded;
  LimitInfo({required this.limitGB, this.baseMB = 0, this.exceeded = false});

  factory LimitInfo.fromJson(Map<String, dynamic> j) => LimitInfo(
        limitGB: (j['limitGB'] ?? 0).toDouble(),
        baseMB: (j['baseMB'] ?? 0).toDouble(),
        exceeded: j['exceeded'] == true,
      );
  Map<String, dynamic> toJson() => {'limitGB': limitGB, 'baseMB': baseMB, 'exceeded': exceeded};
}

class Store extends ChangeNotifier {
  String ip = '192.168.0.1';
  String username = 'admin';
  String password = '';
  bool loggedIn = false;
  TendaClient? client;
  Map<String, RouterDevice> devices = {};
  List<String> blacklist = [];
  Map<String, LimitInfo> limits = {};
  Map<String, String> customNames = {};
  List<WifiBand> wifi = [];
  GuestInfo? guest;
  bool loading = false;
  String? lastError;

  static const _kCreds = 'creds';
  static const _kLimits = 'limits';
  static const _kNames = 'names';

  static Future<Store> load() async {
    final p = await SharedPreferences.getInstance();
    final s = Store();
    final c = p.getString(_kCreds);
    if (c != null) {
      final j = json.decode(c) as Map<String, dynamic>;
      s.ip = '${j['ip'] ?? '192.168.0.1'}';
      s.username = '${j['username'] ?? 'admin'}';
      s.password = '${j['password'] ?? ''}';
      s.loggedIn = s.password.isNotEmpty;
    }
    final l = p.getString(_kLimits);
    if (l != null) {
      (json.decode(l) as Map).forEach((k, v) =>
          s.limits['$k'] = LimitInfo.fromJson(Map<String, dynamic>.from(v as Map)));
    }
    final n = p.getString(_kNames);
    if (n != null) {
      (json.decode(n) as Map).forEach((k, v) => s.customNames['$k'] = '$v');
    }
    if (s.loggedIn) s.client = TendaClient(s.ip, s.username, s.password);
    return s;
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _kCreds, json.encode({'ip': ip, 'username': username, 'password': password}));
    await p.setString(_kLimits, json.encode(limits.map((k, v) => MapEntry(k, v.toJson()))));
    await p.setString(_kNames, json.encode(customNames));
  }

  Future<void> login({required String ip, required String username, required String password}) async {
    this.ip = ip.trim();
    this.username = username.trim().isEmpty ? 'admin' : username.trim();
    this.password = password;
    client = TendaClient(this.ip, this.username, this.password);
    await client!.login();
    loggedIn = true;
    await _save();
    await Workmanager().registerPeriodicTask(
      'tenda-limits',
      'checkDeviceLimits',
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.keep,
    );
    await refresh();
  }

  Future<void> refresh() async {
    if (client == null) return;
    loading = true;
    notifyListeners();
    try {
      final list = await client!.getDevices();
      devices = {for (final d in list) d.mac: d};
      blacklist = (await client!.getBlacklist()).map((e) => e.toUpperCase()).toList();
      await enforceLimits();
      try {
        wifi = await client!.getWifi();
        guest = await client!.getGuest();
      } catch (_) {}
      lastError = null;
    } catch (e) {
      lastError = arError(e);
    }
    loading = false;
    notifyListeners();
  }

  Future<void> enforceLimits() async {
    if (client == null) return;
    var changed = false;
    for (final entry in limits.entries) {
      final mac = entry.key.toUpperCase();
      final li = entry.value;
      final d = devices[mac];
      final totalMB = d == null ? 0.0 : d.totalMB;
      final usageMB = totalMB >= li.baseMB ? totalMB - li.baseMB : totalMB;
      final blocked = blacklist.contains(mac);
      if (li.limitGB > 0 && usageMB / 1024 >= li.limitGB && !blocked) {
        blacklist.add(mac);
        li.exceeded = true;
        changed = true;
      } else if ((li.limitGB == 0 || usageMB / 1024 < li.limitGB) && li.exceeded && blocked) {
        blacklist.remove(mac);
        li.exceeded = false;
        changed = true;
      }
    }
    if (changed) {
      await client!.setBlacklist(blacklist);
      await _save();
    }
  }

  bool isBlocked(String mac) => blacklist.contains(mac.toUpperCase());

  Future<void> setBlocked(String mac, bool blocked) async {
    mac = mac.toUpperCase();
    if (blocked) {
      if (!blacklist.contains(mac)) blacklist.add(mac);
    } else {
      blacklist.remove(mac);
    }
    await client!.setBlacklist(blacklist);
    notifyListeners();
  }

  Future<void> saveLimit(String mac, double gb) async {
    mac = mac.toUpperCase();
    final d = devices[mac];
    final base = d == null ? 0.0 : d.totalMB;
    limits[mac] = LimitInfo(limitGB: gb, baseMB: base, exceeded: false);
    await _save();
    if (blacklist.contains(mac)) {
      blacklist.remove(mac);
      await client!.setBlacklist(blacklist);
    }
    notifyListeners();
  }

  Future<void> clearLimit(String mac) async {
    mac = mac.toUpperCase();
    limits.remove(mac);
    await _save();
    if (blacklist.contains(mac)) {
      blacklist.remove(mac);
      await client!.setBlacklist(blacklist);
    }
    notifyListeners();
  }

  double usageGB(String mac) {
    final d = devices[mac.toUpperCase()];
    final li = limits[mac.toUpperCase()];
    if (d == null || li == null) return 0;
    final total = d.totalMB;
    final usage = total >= li.baseMB ? total - li.baseMB : total;
    return usage / 1024;
  }

  String displayName(RouterDevice d) {
    final custom = customNames[d.mac];
    if (custom != null && custom.isNotEmpty) return custom;
    if (d.name.isNotEmpty) return d.name;
    return 'جهاز ${d.mac.length > 8 ? d.mac.substring(0, 8) : d.mac}';
  }

  Future<void> setName(String mac, String name) async {
    mac = mac.toUpperCase();
    customNames[mac] = name.trim();
    await _save();
    notifyListeners();
    try {
      await client?.renameDevice(devices[mac]?.id ?? '', name.trim());
    } catch (_) {}
  }

  Future<void> fetchWifi() async {
    if (client == null) return;
    try {
      wifi = await client!.getWifi();
      guest = await client!.getGuest();
      notifyListeners();
    } catch (e) {
      lastError = arError(e);
      notifyListeners();
    }
  }

  Future<void> saveBand(WifiBand b) async {
    await client!.setWifi(b);
    await fetchWifi();
  }

  Future<void> saveGuest(GuestInfo g) async {
    await client!.setGuest(g);
    guest = g;
    notifyListeners();
  }

  Future<void> logout() async {
    loggedIn = false;
    client = null;
    devices.clear();
    final p = await SharedPreferences.getInstance();
    await p.remove(_kCreds);
    notifyListeners();
  }
}

// فحص حدود البيانات في الخلفية (كل 15 دقيقة تقريبًا)
class LimitEnforcer {
  static Future<void> run() async {
    final p = await SharedPreferences.getInstance();
    final c = p.getString('creds');
    if (c == null) return;
    final j = json.decode(c) as Map<String, dynamic>;
    final client = TendaClient('${j['ip'] ?? '192.168.0.1'}', '${j['username'] ?? 'admin'}',
        '${j['password'] ?? ''}');
    await client.login();
    final devices = await client.getDevices();
    final byMac = {for (final d in devices) d.mac: d};
    final blacklist =
        (await client.getBlacklist()).map((e) => e.toUpperCase()).toList();
    final limitsRaw = p.getString('limits');
    if (limitsRaw == null) return;
    final limits = (json.decode(limitsRaw) as Map).map((k, v) =>
        MapEntry('$k', LimitInfo.fromJson(Map<String, dynamic>.from(v as Map))));
    var changed = false;
    limits.forEach((mac, li) {
      final d = byMac[mac.toUpperCase()];
      final total = d == null ? 0.0 : d.totalMB;
      final usage = total >= li.baseMB ? total - li.baseMB : total;
      final blocked = blacklist.contains(mac.toUpperCase());
      if (li.limitGB > 0 && usage / 1024 >= li.limitGB && !blocked) {
        blacklist.add(mac.toUpperCase());
        li.exceeded = true;
        changed = true;
      }
    });
    if (changed) {
      await client.setBlacklist(blacklist);
      await p.setString(
          'limits', json.encode(limits.map((k, v) => MapEntry(k, v.toJson()))));
    }
  }
}
