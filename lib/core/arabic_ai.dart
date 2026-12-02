import 'store.dart';
import 'tenda_client.dart';

class AiMessage {
  final String text;
  final bool isUser;
  AiMessage(this.text, this.isUser);
}

class ArabicAi {
  final Store store;
  ArabicAi(this.store);

  static String normalize(String s) {
    var t = s;
    const arDigits = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      t = t.replaceAll(arDigits[i], '$i');
    }
    t = t.replaceAll(RegExp(r'[ً-ٰٟـ]'), '');
    t = t.replaceAll(RegExp('[أإآٱ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه');
    t = t.toLowerCase();
    t = t.replaceAll(RegExp(r'[^ء-غف-يa-z0-9.\s]'), ' ');
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  bool _has(String cmd, List<String> keys) => keys.any(cmd.contains);

  String _names() {
    if (store.devices.isEmpty) return 'مفيش أجهزة متصلة دلوقتي.';
    return store.devices.values.map((d) => store.displayName(d)).join('، ');
  }

  RouterDevice? _findDevice(String cmd) {
    RouterDevice? best;
    var bestLen = 0;
    for (final d in store.devices.values) {
      final cands = <String>{
        normalize(store.displayName(d)),
        normalize(d.name),
        d.mac.toLowerCase(),
      };
      for (final c in cands) {
        if (c.length >= 2 && cmd.contains(c) && c.length > bestLen) {
          best = d;
          bestLen = c.length;
        }
      }
    }
    return best;
  }

  String? _after(String cmd, List<String> keys) {
    for (final k in keys) {
      final i = cmd.indexOf(k);
      if (i >= 0) {
        var v = cmd.substring(i + k.length).trim();
        for (final filler in ['الواي فاي', 'الواي', 'فاي', 'الشبكه', 'الشبكة', 'بتاعتها', 'بتاعته', 'بتاعة', 'بتاع', 'النت']) {
          if (v.startsWith(filler)) {
            v = v.substring(filler.length).trim();
          }
        }
        v = v.replaceAll(RegExp(r'^(لـ|لي|ل|الي|الى|عنه|عن|علي|على)\s*'), '').trim();
        return v.isEmpty ? null : v;
      }
    }
    return null;
  }

  double? _number(String cmd) {
    final m = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(cmd);
    return m == null ? null : double.tryParse(m.group(1)!);
  }

  String? _site(String cmd) {
    for (final tok in cmd.split(' ')) {
      if (tok.contains('.') &&
          !tok.startsWith('192.168') &&
          RegExp(r'^[a-z0-9\.\-]+$').hasMatch(tok)) {
        return tok.replaceAll(RegExp(r'^www\.'), '');
      }
    }
    return null;
  }

  Future<String> _blockSite(String cmd) async {
    final d = _findDevice(cmd);
    final site = _site(cmd);
    if (site == null) return 'قول اسم الموقع، مثال: احظر موقع facebook.com على جهاز أحمد';
    if (d == null) return 'حدد الجهاز من دول: ${_names()}';
    final rules = await store.client!.getUrlRules();
    rules.removeWhere((r) => r.mac == d.mac && r.url == site);
    rules.add(UrlRule(d.mac, site));
    await store.client!.setUrlRules(rules);
    return 'تم ✅ حظرت موقع $site على جهاز ${store.displayName(d)}.';
  }

  Future<String> _unblockSite(String cmd) async {
    final d = _findDevice(cmd);
    final site = _site(cmd);
    if (site == null) return 'قول اسم الموقع، مثال: افتح موقع facebook.com على جهاز أحمد';
    if (d == null) return 'حدد الجهاز من دول: ${_names()}';
    final rules = await store.client!.getUrlRules();
    final before = rules.length;
    rules.removeWhere((r) => r.mac == d.mac && r.url == site);
    if (rules.length == before) return 'الموقع $site مش محظور أصلًا على ${store.displayName(d)}.';
    await store.client!.setUrlRules(rules);
    return 'تم ✅ فتحت موقع $site على جهاز ${store.displayName(d)}.';
  }

  Future<String> handle(String raw) async {
    if (store.client == null) return 'سجّل دخولك للراوتر الأول.';
    final cmd = normalize(raw);
    if (cmd.isEmpty) return 'اكتب أمر أو سؤال بالعربي…';
    try {
      if (_has(cmd, ['موقع', 'مواقع']) && _has(cmd, ['احظر', 'امنع', 'اقفل', 'حظر'])) {
        return await _blockSite(cmd);
      }
      if (_has(cmd, ['موقع', 'مواقع']) && _has(cmd, ['افتح', 'سمح', 'فك', 'شيل', 'امسح'])) {
        return await _unblockSite(cmd);
      }
      if (_has(cmd, ['جيجا', 'جي بي', 'gb']) && _has(cmd, ['حدد', 'حد', 'اقصي', 'مسموح', 'ظبط'])) {
        final d = _findDevice(cmd);
        final n = _number(cmd);
        if (d == null) return 'حدد اسم الجهاز. الأجهزة المتصلة: ${_names()}';
        if (n == null) return 'قول الرقم بالجيجا، مثال: حدد لجهاز أحمد 30 جيجا';
        await store.saveLimit(d.mac, n);
        return 'تم ✅ حددت لجهاز ${store.displayName(d)} حد $n جيجا — لما يستهلكهم النت هيتقفل عنه أوتوماتيك.';
      }
      if (_has(cmd, ['الحد']) && _has(cmd, ['امسح', 'شيل', 'الغي', 'الغاء'])) {
        final d = _findDevice(cmd);
        if (d == null) return 'حدد الجهاز اللي عايز تمسح حده: ${_names()}';
        await store.clearLimit(d.mac);
        return 'تم ✅ مسحت حد الاستهلاك لجهاز ${store.displayName(d)} ورجعتله النت.';
      }
      if (_has(cmd, ['الضيوف'])) {
        final on = _has(cmd, ['شغل', 'افتح', 'فعل']);
        final off = _has(cmd, ['اقفل', 'عطل', 'اوقف']);
        if (on || off) {
          final g = await store.client!.getGuest();
          g.enabled = on;
          await store.client!.setGuest(g);
          await store.fetchWifi();
          return on
              ? 'تم ✅ شغلت شبكة الضيوف (${g.ssid}).'
              : 'تم ✅ قفلت شبكة الضيوف.';
        }
      }
      final blockNet = _has(cmd, ['اقفل', 'افصل', 'امنع', 'اوقف', 'حظر', 'قطع']);
      final openNet = _has(cmd, ['افتح', 'رجع', 'سمح', 'شغل', 'فك']);
      if ((blockNet || openNet) && _has(cmd, ['نت', 'انترنت', 'الشبكه', 'الشبكة'])) {
        final d = _findDevice(cmd);
        if (d == null) return 'قولي اسم الجهاز من دول: ${_names()}';
        await store.setBlocked(d.mac, blockNet);
        return blockNet
            ? 'تم ✅ قفلت النت عن ${store.displayName(d)}.'
            : 'تم ✅ رجعت النت لجهاز ${store.displayName(d)}.';
      }
      if (_has(cmd, ['باسورد', 'كلمه السر', 'كلمه سر']) && _has(cmd, ['غير', 'حط', 'خلي', 'عدل', 'اعمل'])) {
        final v = _after(cmd, ['باسورد', 'كلمه السر', 'كلمه سر']);
        if (v == null || v.contains('باسورد')) {
          return 'قول الباسورد الجديد، مثال: غير باسورد الواي فاي لـ 12345678';
        }
        final bands = await store.client!.getWifi();
        if (bands.isEmpty) return 'مش لاقي شبكات الواي فاي على الراوتر.';
        final is5 = _has(cmd, ['5g', '5 جي', '5جي', 'الخامسه', 'الخامس']);
        WifiBand? target;
        for (final b in bands) {
          if (is5 && b.band.contains('5')) target = b;
          if (!is5 && b.band.contains('2.4')) target = b;
        }
        target ??= bands.first;
        await store.client!.setWifi(target.copyWith(password: v));
        await store.fetchWifi();
        return 'تم ✅ غيرت باسورد شبكة ${target.band} ($v). الأجهزة هتتفصل وتتصل تاني بالباسورد الجديد.';
      }
      if (_has(cmd, ['اسم الشبكه', 'اسم الواي فاي', 'الاسم']) && _has(cmd, ['غير', 'حط', 'خلي', 'عدل', 'اعمل'])) {
        final v = _after(cmd, ['اسم الشبكه', 'اسم الواي فاي', 'الاسم']);
        if (v == null) return 'قول الاسم الجديد، مثال: غير اسم الشبكة لـ بيتنا';
        final bands = await store.client!.getWifi();
        if (bands.isEmpty) return 'مش لاقي شبكات الواي فاي على الراوتر.';
        final is5 = _has(cmd, ['5g', '5 جي', '5جي', 'الخامسه', 'الخامس']);
        WifiBand? target;
        for (final b in bands) {
          if (is5 && b.band.contains('5')) target = b;
          if (!is5 && b.band.contains('2.4')) target = b;
        }
        target ??= bands.first;
        await store.client!.setWifi(target.copyWith(ssid: v));
        await store.fetchWifi();
        return 'تم ✅ غيرت اسم شبكة ${target.band} إلى "$v".';
      }
      if (_has(cmd, ['استهلك', 'استهلاك', 'صرف', 'مصروف'])) {
        final d = _findDevice(cmd);
        if (d == null && store.devices.isNotEmpty) {
          await store.refresh();
          return 'الاستهلاك التقريبي لكل جهاز من إحصائيات الراوتر:\n' +
              store.devices.values
                  .map((x) => '• ${store.displayName(x)}: ${x.totalGB.toStringAsFixed(2)} جيجا')
                  .join('\n');
        }
        if (d == null) return 'مفيش أجهزة متصلة دلوقتي.';
        final lim = store.limits[d.mac];
        final usage = store.usageGB(d.mac);
        var r = 'جهاز ${store.displayName(d)} استهلك ${d.totalGB.toStringAsFixed(2)} جيجا إجمالي (تقريبي حسب إحصائيات الراوتر).';
        if (lim != null) {
          r += '\nمن حدّه (${lim.limitGB} جيجا) استهلك ${usage.toStringAsFixed(2)} جيجا.';
        }
        return r;
      }
      if (_has(cmd, ['اجهزه', 'الاجهزه', 'جهاز']) && _has(cmd, ['ايه', 'متصله', 'قايمه', 'كام', 'عندي'])) {
        await store.refresh();
        if (store.devices.isEmpty) return 'مفيش أجهزة متصلة دلوقتي.';
        return 'الأجهزة المتصلة (${store.devices.length}):\n' +
            store.devices.values
                .map((d) =>
                    '• ${store.displayName(d)} — ${d.mac}${store.isBlocked(d.mac) ? ' (النت مقفول)' : ''}')
                .join('\n');
      }
      if (_has(cmd, ['اعاده تشغيل', 'اعد تشغيل', 'ريستارت', 'ريبوت']) ||
          (cmd.contains('تشغيل') && cmd.contains('الراوتر'))) {
        await store.client!.reboot();
        return 'تم ✅ بعت أمر إعادة تشغيل للراوتر — استنى دقيقة تقريبًا لحد ما يرجع.';
      }
      if (_has(cmd, ['النت شغال', 'شغاله', 'حاله', 'حاله الراوتر'])) {
        final st = await store.client!.getStatus();
        final wan = '${st['wanStatus'] ?? st['connectStatus'] ?? st['internetStatus'] ?? ''}'.toLowerCase();
        final net = wan.contains('connect') || wan.contains('up') ? 'شغال ✅' : 'مش متصل ⚠️';
        return 'حالة الراوتر: النت $net — الأجهزة المتصلة: ${store.devices.length}.';
      }
      return 'مش فاهم الأمر ده. جرّب:\n'
          '• "الأجهزة المتصلة"\n'
          '• "كم استهلك جهاز أحمد"\n'
          '• "اقفل النت عن جهاز أحمد" / "افتح النت لجهاز أحمد"\n'
          '• "غير باسورد الواي فاي لـ 12345678"\n'
          '• "شغل شبكة الضيوف"\n'
          '• "حدد لجهاز أحمد 30 جيجا"\n'
          '• "احظر موقع facebook.com على جهاز أحمد"\n'
          '• "أعد تشغيل الراوتر"';
    } catch (e) {
      return arError(e);
    }
  }
}
