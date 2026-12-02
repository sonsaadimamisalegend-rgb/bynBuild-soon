import 'package:flutter/material.dart';
import '../core/store.dart';
import '../core/tenda_client.dart';

class GuestPage extends StatefulWidget {
  final Store store;
  const GuestPage({super.key, required this.store});
  @override
  State<GuestPage> createState() => _GuestPageState();
}

class _GuestPageState extends State<GuestPage> {
  late final TextEditingController _ssid;
  late final TextEditingController _pass;
  late bool _enabled;
  bool _saving = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _ssid = TextEditingController();
    _pass = TextEditingController();
    _enabled = false;
    _init();
  }

  Future<void> _init() async {
    await widget.store.fetchWifi();
    final g = widget.store.guest;
    if (g != null && mounted) {
      setState(() {
        _ssid.text = g.ssid;
        _pass.text = g.password;
        _enabled = g.enabled;
        _loaded = true;
      });
    } else if (mounted) {
      setState(() => _loaded = true);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.store.saveGuest(GuestInfo(enabled: _enabled, ssid: _ssid.text.trim(), password: _pass.text));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ شبكة الضيوف ✅')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('شبكة الضيوف')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SwitchListTile(
                  title: const Text('تشغيل شبكة الضيوف'),
                  subtitle: const Text('شبكة منفصلة للزوار — أمن من إعطاء باسورد شبكتك الأساسية'),
                  value: _enabled,
                  onChanged: (v) => setState(() => _enabled = v),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _ssid,
                  decoration: const InputDecoration(labelText: 'اسم شبكة الضيوف'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _pass,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'كلمة السر'),
                ),
                const SizedBox(height: 16),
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
    );
  }
}
