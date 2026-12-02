import 'package:flutter/material.dart';
import '../core/store.dart';

class LoginScreen extends StatefulWidget {
  final Store store;
  const LoginScreen({super.key, required this.store});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _ip = TextEditingController(text: '192.168.0.1');
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _needUser = false;
  bool _busy = false;
  String? _error;

  Future<void> _login() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.store.login(
        ip: _ip.text,
        username: _needUser ? _user.text : 'admin',
        password: _pass.text,
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.wifi, size: 72, color: Color(0xFFFF6A00)),
                const SizedBox(height: 12),
                Text('تيندا الذكي',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 4),
                Text('إدارة راوتر تندا AC5 بالعربي — من غير ما تفتح صفحة الويب',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 24),
                TextField(
                  controller: _ip,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'عنوان الراوتر (IP)',
                    prefixIcon: Icon(Icons.router),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pass,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'كلمة سر الدخول للراوتر',
                    helperText: 'مش باسورد الواي فاي — هي اللي اتحددت أول ما ركبت الراوتر',
                    prefixIcon: Icon(Icons.lock),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 4),
                CheckboxListTile(
                  value: _needUser,
                  onChanged: (v) => setState(() => _needUser = v ?? false),
                  title: const Text('الراوتر محتاج اسم مستخدم'),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
                if (_needUser)
                  TextField(
                    controller: _user,
                    decoration: const InputDecoration(
                      labelText: 'اسم المستخدم',
                      hintText: 'admin',
                      border: OutlineInputBorder(),
                    ),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(_error!, style: TextStyle(color: Colors.red.shade900)),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _busy ? null : _login,
                  icon: _busy
                      ? const SizedBox(
                          width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.login),
                  label: Text(_busy ? 'جارِ الدخول…' : 'دخول'),
                  style: FilledButton.styleFrom(padding: const EdgeInsets.all(16)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
