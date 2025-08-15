import 'dart:convert';
import 'dart:html' as html;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as xlsio;

class MainEntryScreen extends StatefulWidget {
  final String jobCode;
  final List<List<String>>? initialEntries;

  const MainEntryScreen({
    super.key,
    required this.jobCode,
    this.initialEntries,
  });

  @override
  State<MainEntryScreen> createState() => _MainEntryScreenState();
}

class _MainEntryScreenState extends State<MainEntryScreen> {
  // Ses
  final AudioPlayer _player = AudioPlayer();

  // Veri
  final List<List<String>> _entries = []; // Yeni en üstte
  final List<DateTime> _timestamps = [];

  // UI
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _scroll = ScrollController();

  final List<String> _labels = const [
    'Cihaz Seri No',
    'Panel No',
    'Anakart SN',
    'Bandrol No',
    'Pixel',
  ];

  List<String> _tempRow = List.filled(5, '');
  int _currentField = 0; // 0..4
  String _infoText = 'Cihaz Seri No okutunuz...';
  String? _warning;

  // Bandrol dup kontrolü (checkbox)
  bool _checkBandrol = true; // varsayılan açık
  static const _kBandrol = 'saved_bandrol_check';

  @override
  void initState() {
    super.initState();

    // 1) Parametre ile geldiyse
    if (widget.initialEntries != null) {
      _entries.addAll(widget.initialEntries!);
      _timestamps.addAll(
        List.generate(widget.initialEntries!.length, (_) => DateTime.now()),
      );
    } else {
      // 2) Aksi halde localStorage’dan (aynı iş emri ise)
      final savedJob = html.window.localStorage['saved_job'];
      final savedEntries = html.window.localStorage['saved_entries'];
      final savedTimes = html.window.localStorage['saved_timestamps'];
      if (savedJob == widget.jobCode && savedEntries != null) {
        try {
          final decoded = jsonDecode(savedEntries) as List<dynamic>;
          final list = decoded
              .map<List<String>>((e) => List<String>.from(e))
              .toList();
          _entries.addAll(list);

          if (savedTimes != null) {
            final tDecoded = jsonDecode(savedTimes) as List<dynamic>;
            _timestamps.addAll(
              tDecoded
                  .map<DateTime>((s) => DateTime.parse(s as String))
                  .toList(),
            );
          } else {
            _timestamps.addAll(
                List.generate(_entries.length, (_) => DateTime.now()));
          }
        } catch (_) {
          // Yoksay
        }
      }
    }

    // Bandrol check tercih
    final savedBandrol = html.window.localStorage[_kBandrol];
    if (savedBandrol != null) {
      _checkBandrol = savedBandrol == 'true';
    }

    // Odak
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).requestFocus(_focusNode);
    });
  }

  // Her başarılı adımda diske yaz
  void _persist() {
    html.window.localStorage['saved_entries'] = jsonEncode(_entries);
    html.window.localStorage['saved_timestamps'] =
        jsonEncode(_timestamps.map((e) => e.toIso8601String()).toList());
    html.window.localStorage['saved_job'] = widget.jobCode;
    html.window.localStorage[_kBandrol] = _checkBandrol.toString();
  }

  Future<void> _beepOk() async {
    try {
      await _player.play(AssetSource('ok.mp3'));
    } catch (_) {}
  }

  Future<void> _beepErr() async {
    try {
      await _player.play(AssetSource('error.mp3'));
    } catch (_) {}
  }

  void _nextFocus() {
    _controller.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).requestFocus(_focusNode);
    });
  }

  void _handleScan(String raw) async {
    final value = raw.trim();
    if (value.isEmpty) return;

    // Dup kontrol: Pixel (4) her zaman hariç; Bandrol (3) tik'e göre dahil/haric
    final kontrolLimit = _checkBandrol ? 4 : 3; // sublist(0, limit) -> 0..3 veya 0..2
    final mustCheck =
        _currentField != 4 && (_checkBandrol ? _currentField <= 3 : _currentField <= 2);

    if (mustCheck &&
        (_entries.any((r) => r.sublist(0, kontrolLimit).contains(value)) ||
            _tempRow.sublist(0, kontrolLimit).contains(value))) {
      setState(() => _warning = '⚠️ $value zaten girilmiş!');
      await _beepErr();
      _nextFocus();
      return;
    }

    // Değeri geçici satıra yaz
    _tempRow[_currentField] = value;
    _currentField++;

    if (_currentField == 5) {
      // Satır tamamlandı -> en üste ekle
      _entries.insert(0, List<String>.from(_tempRow));
      _timestamps.insert(0, DateTime.now());
      _persist();

      // Sıfırla
      _tempRow = List.filled(5, '');
      _currentField = 0;
      _infoText = '${_labels[0]} okutunuz...';
      _warning = null;

      await _beepOk();
      setState(() {});
      _nextFocus();
      return;
    }

    // Devam
    setState(() {
      _infoText = '${_labels[_currentField]} okutunuz...';
      _warning = null;
    });
    _nextFocus();
  }

  // Başlık hücresi
  TableRow _buildHeader() {
    final headers = ['Sıra No', ..._labels];
    return TableRow(
      children: headers
          .map(
            (h) => Container(
          padding: const EdgeInsets.all(8),
          color: Colors.blueGrey.shade600,
          child: Center(
            child: Text(
              h,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold),
            ),
          ),
        ),
      )
          .toList(),
    );
  }

  // Geçici (girilen) satır – her zaman en üstte
  TableRow _buildTempRow() {
    return TableRow(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          color: Colors.orange.shade100,
          child: Center(child: Text('${_entries.length + 1}')), // Sıradaki No
        ),
        ...List.generate(
          _labels.length,
              (i) => Container(
            padding: const EdgeInsets.all(8),
            color: _tempRow[i].isNotEmpty ? Colors.green.shade100 : null,
            child: Center(child: Text(_tempRow[i])),
          ),
        ),
      ],
    );
  }

  // Kayıtlı satırlar
  TableRow _buildRow(List<String> row, int index) {
    final displayIndex = _entries.length - index; // ekranda yeni → büyük numara
    return TableRow(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          color: Colors.green.shade100,
          child: Center(child: Text('$displayIndex')),
        ),
        ...row.map(
              (cell) => Container(
            padding: const EdgeInsets.all(8),
            child: Center(child: Text(cell)),
          ),
        ),
      ],
    );
  }

  Future<void> _exportExcel() async {
    final wb = xlsio.Workbook();
    final ws = wb.worksheets[0];

    // Stiller
    final header = wb.styles.add('header');
    header.backColor = '#455A64';
    header.fontColor = '#FFFFFF';
    header.bold = true;
    header.hAlign = xlsio.HAlignType.center;
    header.borders.all.lineStyle = xlsio.LineStyle.thin;

    final cell = wb.styles.add('cell');
    cell.hAlign = xlsio.HAlignType.center;
    cell.borders.all.lineStyle = xlsio.LineStyle.thin;

    // Başlıklar
    final headers = ['Sıra No', ..._labels, 'Tarih', 'İş Emri'];
    for (var c = 0; c < headers.length; c++) {
      final rg = ws.getRangeByIndex(1, c + 1);
      rg.setText(headers[c]);
      rg.cellStyle = header;
      ws.getRangeByIndex(1, c + 1).columnWidth = 22;
    }

    // Excel'de 1..N (kronolojik ↑)
    final dateFmt = DateFormat('dd-MM-yyyy HH:mm');
    final revEntries = _entries.reversed.toList();
    final revTimes = _timestamps.reversed.toList();

    for (var i = 0; i < revEntries.length; i++) {
      final rowIdx = i + 2;

      ws.getRangeByIndex(rowIdx, 1).setNumber((i + 1).toDouble());
      ws.getRangeByIndex(rowIdx, 1).cellStyle = cell;

      final row = revEntries[i];
      for (var j = 0; j < row.length; j++) {
        final rg = ws.getRangeByIndex(rowIdx, j + 2);
        rg.setText(row[j]);
        rg.cellStyle = cell;
      }

      final dateCell = ws.getRangeByIndex(rowIdx, row.length + 2);
      dateCell.setText(dateFmt.format(revTimes[i]));
      dateCell.cellStyle = cell;

      final jobCell = ws.getRangeByIndex(rowIdx, row.length + 3);
      jobCell.setText(widget.jobCode);
      jobCell.cellStyle = cell;
    }

    final bytes = wb.saveAsStream();
    wb.dispose();

    final now = DateTime.now();
    final blob = html.Blob([bytes]);
    final url = html.Url.createObjectUrlFromBlob(blob);
    html.AnchorElement(href: url)
      ..setAttribute(
          'download',
          'TV_Imalat_${now.day}-${now.month}-${now.year}_${widget.jobCode}.xlsx')
      ..click();
    html.Url.revokeObjectUrl(url);

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Excel'e aktarıldı"),
        content: const Text('Veriler kaydedildi. Devam etmek mi, yoksa yeni iş emri mi?'),
        actions: [
          TextButton(
            onPressed: () {
              html.window.localStorage.clear(); // tertemiz başlangıç
              Navigator.pop(context); // dialog
              Navigator.pop(context); // iş emri ekranına dön (boş sayfa yok)
            },
            child: const Text('Yeni İş Emri'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Devam Et'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nextIndex = _entries.length + 1;

    return Scaffold(
      appBar: AppBar(
        title: Text('İş Emri - ${widget.jobCode}'),
        automaticallyImplyLeading: false, // geri ok YOK
        actions: [
          // Bandrol kontrol tiki
          Row(
            children: [
              const Text('Bandrolü kontrol et'),
              Checkbox(
                value: _checkBandrol,
                onChanged: (val) {
                  setState(() => _checkBandrol = val ?? true);
                  html.window.localStorage[_kBandrol] = _checkBandrol.toString();
                },
              ),
              const SizedBox(width: 8),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              icon: const Icon(Icons.save_alt),
              label: const Text("Excel'e Aktar"),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
              onPressed: _entries.isEmpty ? null : _exportExcel,
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            // Üst sayaçlar (İş Emri burada TEKRAR ETMİYOR)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Toplam: ${_entries.length}   |   Sıradaki No: $nextIndex',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            Text(_infoText, style: const TextStyle(fontSize: 18)),
            if (_warning != null)
              Text(_warning!, style: const TextStyle(color: Colors.red)),
            TextField(
              controller: _controller,
              focusNode: _focusNode,
              autofocus: true,
              onSubmitted: _handleScan,
              decoration: const InputDecoration(
                hintText: 'Barkod okut...',
                border: UnderlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                controller: _scroll,
                child: Table(
                  border: TableBorder.all(color: Colors.black54),
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    _buildHeader(),
                    // Geçici (girilen) satır her zaman en üstte:
                    _buildTempRow(),
                    // Kayıtlar (son gelen en üstte):
                    ...List.generate(
                      _entries.length,
                          (i) => _buildRow(_entries[i], i),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Column(
              children: const [
                Text(
                  'Kod: Gürkan Erol (Skytech ARGE - Ağustos 2025)',
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 18,
                    fontWeight: FontWeight.normal,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '© Özak Elektronik 2025 - Her Hakkı Saklıdır',
                  style: TextStyle(
                    color: Colors.blue,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
