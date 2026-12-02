import 'package:flutter/material.dart';
import '../core/store.dart';

class MacFilterPage extends StatefulWidget {
  final Store store;
  const MacFilterPage({super.key, required this.store});
  @override
  State<MacFilterPage> createState() => _MacFilterPageState();
}

class _MacFilterPageState extends State<MacFilterPage> {
  Future<void> _addManual() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('إضافة جهاز بالـ MAC'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'AA:BB:CC:DD:EE:FF'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إضافة وقفل النت')),
        ],
      ),
    );
    if (ok != true) return;
    final mac = ctrl.text.trim().toUpperCase();
    if (!RegExp(r'^([0-9A-F]{2}:){5}[0-9A-F]{2}$').hasMatch(mac)) {
      _show('صيغة الـ MAC غلط — المفروض زي AA:BB:CC:DD:EE:FF');
      return;
    }
    try {
      await widget.store.setBlocked(mac, true);
      _show('تم قفل النت عن $mac');
    } catch (e) {
      _show(e.toString());
    }
  }

  void _show(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final known = <String>{...store.devices.keys, ...store.blacklist};
    final list = known.toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('فلتر MAC — تحديد الأجهزة'),
        actions: [IconButton(onPressed: _addManual, icon: const Icon(Icons.add))],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.orange.shade50,
            padding: const EdgeInsets.all(12),
            child: const Text(
              'في تندا AC5 الفلتر بيشتغل عبر قائمة الحظر: أي جهاز تطفي المفتاح بتاعه يتمنع من النت فورًا. الأجهزة المتصلة ظاهرة تحت عشان تتحكم فيها مباشرة (مش هيقولك "لا يوجد أجهزة").',
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? const Center(child: Text('مفيش أجهزة — اضغط + عشان تضيف MAC يدوي'))
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final mac = list[i];
                      final d = store.devices[mac];
                      final allowed = !store.isBlocked(mac);
                      return SwitchListTile(
                        title: Text(d == null ? 'جهاز غير متصل' : store.displayName(d)),
                        subtitle: Text(mac, style: const TextStyle(fontSize: 12)),
                        value: allowed,
                        onChanged: (on) async {
                          try {
                            await store.setBlocked(mac, !on);
                          } catch (e) {
                            _show(e.toString());
                          }
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
