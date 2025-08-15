import 'dart:html' as html; // web'de localStorage için
import 'dart:convert';

import 'package:flutter/material.dart';
import 'main_entry_screen.dart';

void main() {
  runApp(const BarkodApp());
}

class BarkodApp extends StatelessWidget {
  const BarkodApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Barkod PWA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
      ),
      home: const JobCodeScreen(),
    );
  }
}

/// İlk ekran: İş emri girişi.
/// Eğer localStorage’da veri varsa açılışta “Devam et mi / Yeni iş emri mi?” sorar.
class JobCodeScreen extends StatefulWidget {
  const JobCodeScreen({super.key});

  @override
  State<JobCodeScreen> createState() => _JobCodeScreenState();
}

class _JobCodeScreenState extends State<JobCodeScreen> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();

    // Açılışta kayıtlı veri varsa diyalog sor.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final saved = html.window.localStorage['saved_entries'];
      final savedJob = html.window.localStorage['saved_job'];
      if (saved != null && savedJob != null) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Kayıt bulundu'),
            content: Text(
              "Son iş emri: $savedJob\n\nKayıtlı verilerle devam edilsin mi?",
            ),
            actions: [
              TextButton(
                onPressed: () {
                  // Yeni iş emri — sadece kapan
                  Navigator.pop(context);
                },
                child: const Text('Yeni İş Emri'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                  // Kayıtlı verilerle aç
                  try {
                    final decoded = jsonDecode(saved) as List<dynamic>;
                    final entries = decoded
                        .map<List<String>>((e) => List<String>.from(e))
                        .toList();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => MainEntryScreen(
                          jobCode: savedJob,
                          initialEntries: entries,
                        ),
                      ),
                    );
                  } catch (_) {
                    // Hata olursa yeni iş emrine izin ver
                  }
                },
                child: const Text('Devam Et'),
              ),
            ],
          ),
        );
      }
    });
  }

  void _goNext() {
    final code = _controller.text.trim();
    if (code.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MainEntryScreen(jobCode: code),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('İş Emri Girişi'),
        automaticallyImplyLeading: false, // geri ok YOK
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'İş Emri',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _goNext(),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: const Text('Başla'),
                onPressed: _goNext,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
