import 'package:flutter/material.dart';
import '../core/store.dart';
import '../core/tenda_client.dart';
import 'guest_page.dart';
import 'mac_filter_page.dart';

class WifiTab extends StatelessWidget {
  final Store store;
  const WifiTab({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إعدادات الواي فاي')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (final band in store.wifi) _BandCard(store: store, band: band),
          if (store.wifi.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('اضغط تجديد عشان تجيب إعدادات الشبكات')),
            ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.people),
                  title: const Text('شبكة الضيوف'),
                  subtitle: Text(store.guest == null
                      ? ''
                      : (store.guest!.enabled ? 'شغالة (${store.guest!.ssid})' : 'مقفولة')),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => GuestPage(store: store)));
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.filter_alt),
                  title: const Text('فلتر MAC (تحديد الأجهزة)'),
                  subtitle: Text('${store.blacklist.length} جهاز مقفول عنه النت'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => MacFilterPage(store: store)));
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BandCard extends StatefulWidget {
  final Store store;
  final WifiBand band;
  const _BandCard({required this.store, required this.band});
  @override
  State<_BandCard> createState() => _BandCardState();
}

class _BandCardState extends State<_BandCard> {
  late final TextEditingController _ssid;
  late final TextEditingController _pass;
  late bool _enabled;
  late bool _hidden;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ssid = TextEditingController(text: widget.band.ssid);
    _pass = TextEditingController(text: widget.band.password);
    _enabled = widget.band.enabled;
    _hidden = widget.band.hidden;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.store.saveBand(widget.band.copyWith(
        ssid: _ssid.text.trim(),
        password: _pass.text,
        enabled: _enabled,
        hidden: _hidden,
      ));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تم حفظ إعدادات شبكة ${widget.band.band} ✅')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('شبكة ${widget.band.band}', style: Theme.of(context).textTheme.titleMedium),
                Switch(value: _enabled, onChanged: (v) => setState(() => _enabled = v)),
              ],
            ),
            TextField(
              controller: _ssid,
              decoration: const InputDecoration(labelText: 'اسم الشبكة (SSID)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _pass,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'كلمة السر'),
            ),
            SwitchListTile(
              title: const Text('إخفاء الشبكة'),
              subtitle: const Text('الشبكة مش هتظهر في البحث — لازم إدخالها يدوي'),
              value: _hidden,
              onChanged: (v) => setState(() => _hidden = v),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.save),
                label: const Text('حفظ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
