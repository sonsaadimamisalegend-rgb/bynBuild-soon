import 'package:flutter/material.dart';
import '../core/store.dart';
import 'guest_page.dart';
import 'mac_filter_page.dart';

class HomeTab extends StatelessWidget {
  final Store store;
  const HomeTab({super.key, required this.store});

  String _bandSsid(String bandPart) {
    for (final b in store.wifi) {
      if (b.band.contains(bandPart)) return b.ssid.isEmpty ? '—' : b.ssid;
    }
    return '—';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تيندا الذكي'),
        actions: [
          IconButton(
            tooltip: 'تجديد',
            onPressed: store.loading ? null : () => store.refresh(),
            icon: store.loading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: store.refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (store.lastError != null)
              Card(
                color: Colors.red.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(store.lastError!, style: TextStyle(color: Colors.red.shade900)),
                ),
              ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الراوتر', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    _row(Icons.router, 'العنوان', store.ip),
                    _row(Icons.wifi, 'شبكة 2.4G', _bandSsid('2.4')),
                    _row(Icons.wifi, 'شبكة 5G', _bandSsid('5')),
                    _row(Icons.people, 'شبكة الضيوف',
                        store.guest == null ? '—' : (store.guest!.enabled ? 'شغالة (${store.guest!.ssid})' : 'مقفولة')),
                    _row(Icons.devices_other, 'الأجهزة المتصلة', '${store.devices.length}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _action(context, Icons.people, 'شبكة الضيوف', () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => GuestPage(store: store)));
                }),
                _action(context, Icons.filter_alt, 'فلتر MAC', () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => MacFilterPage(store: store)));
                }),
                _action(context, Icons.restart_alt, 'إعادة تشغيل الراوتر', () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('إعادة تشغيل الراوتر؟'),
                      content: const Text('النت هيقف لحد ما الراوتر يفتح تاني (حوالي دقيقة).'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إعادة تشغيل')),
                      ],
                    ),
                  );
                  if (ok == true) {
                    try {
                      await store.client!.reboot();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إرسال أمر إعادة التشغيل')));
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                      }
                    }
                  }
                }),
                _action(context, Icons.logout, 'تسجيل الخروج', () => store.logout()),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('حدود الاستهلاك', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (store.limits.isEmpty)
                      const Text('لسه ما حددتش حدود — من صفحة أي جهاز في تبويب "الأجهزة" تقدر تحددله حد جيجا ويتقفل عنه النت أوتوماتيك لما يخلصها.'),
                    ...store.limits.entries.map((e) {
                      final d = store.devices[e.key];
                      final name = d == null ? e.key : store.displayName(d);
                      final usage = store.usageGB(e.key);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(name),
                        subtitle: Text('استهلك ${usage.toStringAsFixed(1)} من ${e.value.limitGB} جيجا'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => store.clearLimit(e.key),
                        ),
                      );
                    }),
                    const SizedBox(height: 4),
                    Text('الفحص بيتم كل 15 دقيقة في الخلفية + أول ما تفتح التطبيق.',
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Icon(icon, size: 18, color: Colors.grey),
        const SizedBox(width: 8),
        Text('$label: ', style: const TextStyle(color: Colors.grey)),
        Expanded(child: Text(value)),
      ]),
    );
  }

  Widget _action(BuildContext context, IconData icon, String label, VoidCallback onTap) {
    return ActionChip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      onPressed: onTap,
    );
  }
}
