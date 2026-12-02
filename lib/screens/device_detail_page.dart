import 'package:flutter/material.dart';
import '../core/store.dart';
import '../core/tenda_client.dart';

class DeviceDetailPage extends StatefulWidget {
  final Store store;
  final String mac;
  const DeviceDetailPage({super.key, required this.store, required this.mac});
  @override
  State<DeviceDetailPage> createState() => _DeviceDetailPageState();
}

class _DeviceDetailPageState extends State<DeviceDetailPage> {
  late final TextEditingController _name;
  List<UrlRule> _rules = [];
  bool _rulesLoading = true;
  String? _rulesError;

  Store get store => widget.store;
  String get mac => widget.mac.toUpperCase();

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: store.customNames[mac] ?? store.devices[mac]?.name ?? '');
    _loadRules();
  }

  Future<void> _loadRules() async {
    setState(() {
      _rulesLoading = true;
      _rulesError = null;
    });
    try {
      final all = await store.client!.getUrlRules();
      _rules = all.where((r) => r.mac == mac).toList();
    } catch (e) {
      _rulesError = e.toString();
      _rules = [];
    }
    if (mounted) {
      setState(() => _rulesLoading = false);
    }
  }

  Future<void> _saveRules(List<UrlRule> allRules) async {
    await store.client!.setUrlRules(allRules);
    await _loadRules();
  }

  Future<void> _addSite() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حظر موقع على الجهاز ده'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'اسم الموقع', hintText: 'facebook.com'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حظر')),
        ],
      ),
    );
    if (ok != true) return;
    final site = ctrl.text.trim().replaceAll(RegExp(r'^https?://'), '').replaceAll(RegExp(r'^www\.'), '').split('/').first;
    if (site.isEmpty) return;
    try {
      final all = await store.client!.getUrlRules();
      all.removeWhere((r) => r.mac == mac && r.url == site);
      all.add(UrlRule(mac, site));
      await _saveRules(all);
    } catch (e) {
      _show(e.toString());
    }
  }

  Future<void> _removeSite(UrlRule r) async {
    try {
      final all = await store.client!.getUrlRules();
      all.removeWhere((x) => x.mac == mac && x.url == r.url);
      await _saveRules(all);
    } catch (e) {
      _show(e.toString());
    }
  }

  void _show(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _setLimit() async {
    final current = store.limits[mac];
    final ctrl = TextEditingController(text: current == null ? '' : '${current.limitGB}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('حد الاستهلاك لـ ${store.displayName(store.devices[mac] ?? _placeholder())}'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'الحد بالجيجا', hintText: '30'),
        ),
        actions: [
          if (current != null)
            TextButton(
              onPressed: () async {
                Navigator.pop(c, false);
                await store.clearLimit(mac);
                _show('تم مسح الحد ورجعت النت للجهاز.');
              },
              child: const Text('امسح الحد'),
            ),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true) return;
    final gb = double.tryParse(ctrl.text.trim());
    if (gb == null || gb <= 0) {
      _show('اكتب رقم صحيح بالجيجا.');
      return;
    }
    try {
      await store.saveLimit(mac, gb);
      _show('تم ✅ لما الجهاز يستهلك $gb جيجا النت هيتقفل عنه أوتوماتيك.');
    } catch (e) {
      _show(e.toString());
    }
  }

  RouterDevice _placeholder() => RouterDevice(
      id: '', mac: mac, name: '', ip: '', upSpeed: 0, downSpeed: 0, totalUpMB: 0, totalDownMB: 0, band: '');

  @override
  Widget build(BuildContext context) {
    final d = store.devices[mac];
    final limit = store.limits[mac];
    final usage = store.usageGB(mac);
    final blocked = store.isBlocked(mac);
    return Scaffold(
      appBar: AppBar(title: Text(store.devices[mac] == null ? 'جهاز' : store.displayName(d!))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('بيانات الجهاز', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text('MAC: $mac'),
                  if (d != null) ...[
                    if (d.ip.isNotEmpty) Text('IP: ${d.ip}'),
                    if (d.band.isNotEmpty) Text('الشبكة الحالية: ${d.band}'),
                    Text('السرعة دلوقتي: ⬇ ${d.downSpeed} ك/ث  ⬆ ${d.upSpeed} ك/ث'),
                    Text('الاستهلاك الكلي (تقريبي): ${d.totalGB.toStringAsFixed(2)} جيجا'),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('الاسم', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _name,
                        decoration: const InputDecoration(hintText: 'مثال: موبايل أحمد'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () async {
                        await store.setName(mac, _name.text);
                        _show('تم حفظ الاسم.');
                      },
                      child: const Text('حفظ'),
                    ),
                  ]),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('حد الاستهلاك', style: Theme.of(context).textTheme.titleMedium),
                      TextButton.icon(
                        onPressed: _setLimit,
                        icon: const Icon(Icons.edit),
                        label: Text(limit == null ? 'حدد حد' : 'تعديل'),
                      ),
                    ],
                  ),
                  if (limit == null)
                    const Text('مفيش حد — اضغط "حدد حد" مثلًا 30 جيجا، وبعد ما يستهلكهم النت يتقفل أوتوماتيك.')
                  else ...[
                    LinearProgressIndicator(value: (usage / limit.limitGB).clamp(0, 1)),
                    const SizedBox(height: 8),
                    Text('استهلك ${usage.toStringAsFixed(2)} من ${limit.limitGB} جيجا'),
                    if (limit.exceeded)
                      const Text('الحد اتحدد — النت مقفول عن الجهاز. امسح الحد أو زوده عشان ترجعه.',
                          style: TextStyle(color: Colors.red)),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('مواقع محظورة على الجهاز ده', style: Theme.of(context).textTheme.titleMedium),
                      IconButton(onPressed: _addSite, icon: const Icon(Icons.add)),
                    ],
                  ),
                  if (_rulesLoading)
                    const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
                  else if (_rulesError != null)
                    Text(_rulesError!, style: const TextStyle(color: Colors.red))
                  else if (_rules.isEmpty)
                    const Text('مفيش مواقع محظورة.')
                  else
                    ..._rules.map((r) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(r.url, textDirection: TextDirection.ltr),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () => _removeSite(r),
                          ),
                        )),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: SwitchListTile(
              title: const Text('النت مفتوح للجهاز ده'),
              subtitle: Text(blocked ? 'النت مقفول عن الجهاز' : 'الجهاز شغال عادي'),
              value: !blocked,
              onChanged: (on) async {
                try {
                  await store.setBlocked(mac, !on);
                } catch (e) {
                  _show(e.toString());
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
