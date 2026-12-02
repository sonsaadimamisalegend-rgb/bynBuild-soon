import 'package:flutter/material.dart';
import '../core/store.dart';
import 'device_detail_page.dart';

class DevicesTab extends StatelessWidget {
  final Store store;
  const DevicesTab({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    // كل الأجهزة المعروفة: المتصلة + المحظورة اللي مش متصلة دلوقتي
    final known = <String>{...store.devices.keys, ...store.blacklist};
    final list = known.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('الأجهزة')),
      body: RefreshIndicator(
        onRefresh: store.refresh,
        child: store.loading && store.devices.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : list.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 200),
                      Icon(Icons.devices_other, size: 64, color: Colors.grey),
                      SizedBox(height: 12),
                      Text('مفيش أجهزة متصلة',
                          textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final mac = list[i];
                      final d = store.devices[mac];
                      final blocked = store.isBlocked(mac);
                      final limit = store.limits[mac];
                      final usage = store.usageGB(mac);
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: blocked ? Colors.red.shade100 : Colors.green.shade100,
                            child: Icon(blocked ? Icons.block : Icons.smartphone,
                                color: blocked ? Colors.red : Colors.green),
                          ),
                          title: Text(d == null ? 'جهاز غير متصل' : store.displayName(d)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(mac, style: const TextStyle(fontSize: 12)),
                              if (d != null && d.band.isNotEmpty)
                                Text('الشبكة: ${d.band}', style: const TextStyle(fontSize: 12)),
                              if (d != null)
                                Text('الاستهلاك التقريبي: ${d.totalGB.toStringAsFixed(2)} جيجا',
                                    style: const TextStyle(fontSize: 12)),
                              if (limit != null)
                                Text('الحد: ${usage.toStringAsFixed(1)} / ${limit.limitGB} جيجا',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: limit.exceeded ? Colors.red : Colors.orange)),
                            ],
                          ),
                          trailing: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text('النت', style: TextStyle(fontSize: 11)),
                              Switch(
                                value: !blocked,
                                onChanged: (on) => store.setBlocked(mac, !on),
                              ),
                            ],
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => DeviceDetailPage(store: store, mac: mac)),
                            );
                          },
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
