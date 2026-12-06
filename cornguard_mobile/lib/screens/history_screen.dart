import 'package:flutter/material.dart';
import 'package:cornguard_mobile/models/disease_info.dart';
import 'package:cornguard_mobile/models/history_entry.dart';
import 'package:cornguard_mobile/services/api_services.dart';

/// Halaman Riwayat & Pencarian (SubTask #72).
/// Mengambil data riwayat diagnosa langsung dari Django Backend via JWT.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  static const _primary = Color(0xFF1B5E3A);
  static const _bg = Color(0xFFF6F7F2);
  static const _line = Color(0xFFDCE3D2);
  static const _text = Color(0xFF142218);
  static const _text2 = Color(0xFF56695A);
  static const _soft = Color(0xFFEAF1E6);
  static const _monthShort = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  final _searchCtrl = TextEditingController();
  List<HistoryEntry> _all = [];
  bool _loading = true;
  String? _errorMessage;
  String _query = '';
  final Set<String> _selected = {};
  DateTimeRange? _range;

  @override
  void initState() {
    super.initState();
    _loadFromBackend();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // MENGAMBIL DATA RIWAYAT LANGSUNG DARI BACKEND DJANGO
  Future<void> _loadFromBackend() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final rawList = await ApiServices.getHistory();
      if (!mounted) return;

      final items = rawList
          .map(
            (item) => HistoryEntry.fromHistory(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();

      setState(() {
        _all = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  bool get _hasFilter =>
      _query.trim().isNotEmpty || _selected.isNotEmpty || _range != null;

  List<HistoryEntry> get _filtered {
    final q = _query.trim().toLowerCase();
    return _all.where((e) {
      if (_selected.isNotEmpty &&
          !_selected.contains(DiseaseInfo.bucket(e.disease)))
        return false;
      if (_range != null) {
        final start = DateTime(
          _range!.start.year,
          _range!.start.month,
          _range!.start.day,
        );
        final end = DateTime(
          _range!.end.year,
          _range!.end.month,
          _range!.end.day + 1,
        );
        if (e.createdAt.isBefore(start) || !e.createdAt.isBefore(end))
          return false;
      }
      if (q.isNotEmpty) {
        final info = DiseaseInfo.of(e.disease);
        final hay = '${info.name} ${e.disease} ${formatTanggalJam(e.createdAt)}'
            .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  void _resetFilter() {
    setState(() {
      _searchCtrl.clear();
      _query = '';
      _selected.clear();
      _range = null;
    });
  }

  void _selectNavigationTab(int index) {
    if (index == 0) {
      Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
    } else if (index == 1) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/camera',
        (route) => route.isFirst,
      );
    } else {
      _loadFromBackend();
    }
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final earliest = DateTime(now.year - 2);

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        DateTime? start = _range?.start;
        DateTime? end = _range?.end;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            void applyRange(DateTime first, DateTime last) {
              setState(() => _range = DateTimeRange(start: first, end: last));
              Navigator.pop(dialogContext);
            }

            Future<void> chooseStart() async {
              final picked = await showDatePicker(
                context: dialogContext,
                initialDate: start ?? end ?? today,
                firstDate: earliest,
                lastDate: now,
                helpText: 'Pilih tanggal mulai',
                cancelText: 'Batal',
                confirmText: 'Pilih',
              );
              if (picked == null) return;
              setDialogState(() {
                start = DateTime(picked.year, picked.month, picked.day);
                if (end != null && start!.isAfter(end!)) end = start;
              });
            }

            Future<void> chooseEnd() async {
              final picked = await showDatePicker(
                context: dialogContext,
                initialDate: end ?? start ?? today,
                firstDate: earliest,
                lastDate: now,
                helpText: 'Pilih tanggal akhir',
                cancelText: 'Batal',
                confirmText: 'Pilih',
              );
              if (picked == null) return;
              setDialogState(() {
                end = DateTime(picked.year, picked.month, picked.day);
                if (start != null && end!.isBefore(start!)) start = end;
              });
            }

            Widget preset(String label, DateTime first, DateTime last) {
              return ActionChip(
                label: Text(label),
                onPressed: () => applyRange(first, last),
                backgroundColor: _soft,
                side: BorderSide.none,
                labelStyle: const TextStyle(
                  color: _primary,
                  fontWeight: FontWeight.w600,
                ),
              );
            }

            return Dialog(
              backgroundColor: _bg,
              surfaceTintColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: const BorderSide(color: _line),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 420,
                  maxHeight: MediaQuery.sizeOf(context).height * 0.86,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Filter tanggal',
                            style: TextStyle(
                              color: _text,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tutup',
                          onPressed: () => Navigator.pop(dialogContext),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Pilih periode cepat atau tentukan tanggal sendiri.',
                      style: TextStyle(color: _text2, fontSize: 14),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        preset('Hari ini', today, today),
                        preset('7 hari terakhir', today.subtract(const Duration(days: 6)), today),
                        preset('30 hari terakhir', today.subtract(const Duration(days: 29)), today),
                        preset('Bulan ini', DateTime(today.year, today.month), today),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1, color: _line),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _dateChoice(
                            label: 'DARI',
                            value: start == null ? 'Pilih tanggal' : formatTanggal(start!),
                            onTap: chooseStart,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Icon(Icons.arrow_forward, size: 18, color: _text2),
                        ),
                        Expanded(
                          child: _dateChoice(
                            label: 'SAMPAI',
                            value: end == null ? 'Pilih tanggal' : formatTanggal(end!),
                            onTap: chooseEnd,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        if (_range != null)
                          TextButton(
                            onPressed: () {
                              setState(() => _range = null);
                              Navigator.pop(dialogContext);
                            },
                            child: const Text('Hapus filter'),
                          ),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: start == null || end == null
                              ? null
                              : () => applyRange(start!, end!),
                          style: FilledButton.styleFrom(
                            backgroundColor: _primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          ),
                          icon: const Icon(Icons.check, size: 18),
                          label: const Text('Terapkan'),
                        ),
                      ],
                    ),
                  ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _dateChoice({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        foregroundColor: _text,
        side: const BorderSide(color: _line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        backgroundColor: Colors.white,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: _text2, fontSize: 10, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Row(
            children: [
              const Icon(Icons.calendar_today_outlined, size: 15, color: _primary),
              const SizedBox(width: 6),
              Expanded(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: _text,
        surfaceTintColor: _bg,
        elevation: 0,
        title: const Text(
          'Riwayat Deteksi',
          style: TextStyle(fontWeight: FontWeight.bold, color: _text),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang data',
            onPressed: _loadFromBackend,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _primary))
          : _errorMessage != null
          ? _buildErrorView()
          : Column(
              children: [
                _buildSearch(),
                _buildFilters(),
                Expanded(
                  child: _all.isEmpty
                      ? _emptyAll()
                      : items.isEmpty
                      ? _emptyFilter()
                      : _buildList(items),
                ),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 2,
        onDestinationSelected: _selectNavigationTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.photo_camera_outlined),
            selectedIcon: Icon(Icons.photo_camera_rounded),
            label: 'Diagnosis',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            label: 'Riwayat',
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 60, color: Colors.redAccent),
            const SizedBox(height: 12),
            const Text(
              'Gagal Memuat Riwayat',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _text,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _errorMessage ??
                  'Terjadi kesalahan saat mengambil data dari server.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _text2, fontSize: 15),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _primary),
              onPressed: _loadFromBackend,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          hintText: 'Cari nama penyakit atau tanggal',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Hapus pencarian',
                  onPressed: () => setState(() {
                    _searchCtrl.clear();
                    _query = '';
                  }),
                ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: _line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: _line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: _primary, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          ActionChip(
            avatar: const Icon(Icons.date_range, size: 18),
            label: Text(
              _range == null
                  ? 'Filter tanggal'
                  : '${_duaTanggal(_range!.start)} – ${_duaTanggal(_range!.end)}',
            ),
            backgroundColor: _range == null ? Colors.white : _soft,
            onPressed: _pickRange,
          ),
          if (_range != null)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: IconButton(
                icon: const Icon(Icons.close, size: 18),
                tooltip: 'Hapus filter tanggal',
                onPressed: () => setState(() => _range = null),
              ),
            ),
          const SizedBox(width: 8),
          for (final d in DiseaseInfo.all)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(d.name),
                avatar: CircleAvatar(backgroundColor: d.color, radius: 5),
                selected: _selected.contains(d.label),
                selectedColor: _soft,
                backgroundColor: Colors.white,
                showCheckmark: false,
                onSelected: (v) => setState(
                  () => v ? _selected.add(d.label) : _selected.remove(d.label),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _duaTanggal(DateTime date) =>
      '${date.day} ${_monthShort[date.month - 1]}';

  Widget _buildList(List<HistoryEntry> items) {
    return RefreshIndicator(
      onRefresh: _loadFromBackend,
      color: _primary,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        itemCount: items.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _card(items[index]),
      ),
    );
  }

  Widget _card(HistoryEntry e) {
    final info = DiseaseInfo.of(e.disease);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _showDetail(e),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x07142218),
                blurRadius: 12,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: info.color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(info.icon, color: info.color, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatTanggalJam(e.createdAt),
                      style: const TextStyle(fontSize: 12, color: _text2),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      info.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: _text,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _soft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Kepercayaan: ${formatPersen(e.confidence)}',
                        style: const TextStyle(
                          color: _primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: _text2),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyAll() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.history, size: 64, color: Color(0xFF9AA598)),
            const SizedBox(height: 12),
            const Text(
              'Belum ada pemeriksaan',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _text,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Lakukan deteksi foto daun jagung terlebih dahulu.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _text2),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _primary),
              onPressed: () => Navigator.pushNamed(context, '/camera'),
              child: const Text('Periksa Daun Baru'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyFilter() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off, size: 64, color: Color(0xFF9AA598)),
            const SizedBox(height: 12),
            const Text(
              'Tidak ada hasil',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _text,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Coba ubah kata kunci atau filter.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _text2),
            ),
            if (_hasFilter) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _resetFilter,
                child: const Text('Reset filter'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showDetail(HistoryEntry e) {
    final info = DiseaseInfo.of(e.disease);
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: _line),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: info.color.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(info.icon, color: info.color, size: 25),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Detail diagnosis',
                      style: TextStyle(
                        color: _text,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(dialogContext),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                info.name,
                style: TextStyle(
                  color: info.color,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _bg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'WAKTU PEMERIKSAAN',
                      style: TextStyle(
                        color: _text2,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      formatTanggalJam(e.createdAt),
                      style: const TextStyle(
                        color: _text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Tingkat keyakinan',
                          style: TextStyle(color: _text2, fontSize: 13),
                        ),
                        Text(
                          formatPersen(e.confidence),
                          style: TextStyle(
                            color: info.color,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: e.confidence.clamp(0, 1).toDouble(),
                        minHeight: 8,
                        backgroundColor: Colors.white,
                        color: info.color,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Tutup detail'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
