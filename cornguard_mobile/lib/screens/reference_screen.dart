import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cornguard_mobile/models/external_reference.dart';
import 'package:cornguard_mobile/services/external_reference_service.dart';
import 'package:cornguard_mobile/theme/app_theme.dart';

/// Layar Referensi: ringkasan dari Wikipedia, GBIF, dan OpenAlex.
/// Bisa dibuka dari Beranda, atau dari layar Hasil dengan
/// `ReferenceScreen(initialQuery: namaPenyakit)`.
class ReferenceScreen extends StatefulWidget {
  final String initialQuery;
  const ReferenceScreen({super.key, this.initialQuery = 'Bulai'});

  @override
  State<ReferenceScreen> createState() => _ReferenceScreenState();
}

class _ReferenceScreenState extends State<ReferenceScreen> {
  late final TextEditingController _controller;
  late String _activeQuery;
  final Set<RefPlatform> _platforms = {...RefPlatform.values};
  RefMode _mode = RefMode.pengertian;

  bool _loading = false;
  List<RefPlatformResult> _results = [];

  @override
  void initState() {
    super.initState();
    _activeQuery = widget.initialQuery.replaceAll('_', ' ').trim();
    _controller = TextEditingController(text: _activeQuery);
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_platforms.isEmpty) return;
    setState(() => _loading = true);
    final res = await ExternalReferenceService.fetch(
      _activeQuery,
      _platforms,
      mode: _mode,
    );
    if (!mounted) return;
    setState(() {
      _results = res;
      _loading = false;
    });
  }

  void _search(String q) {
    final text = q.trim();
    if (text.isEmpty) return;
    FocusScope.of(context).unfocus();
    _activeQuery = text;
    _controller.text = text;
    _load();
  }

  void _togglePlatform(RefPlatform p) {
    setState(() {
      if (_platforms.contains(p)) {
        if (_platforms.length > 1) _platforms.remove(p); // minimal 1 platform
      } else {
        _platforms.add(p);
      }
    });
    _load();
  }

  Future<void> _open(String url) async {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak dapat membuka tautan.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Referensi')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.greenSoft,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.line),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.menu_book_rounded, color: AppColors.green, size: 24),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Pelajari penyakit jagung dari berbagai sumber. Gunakan informasi ini sebagai pelengkap rekomendasi diagnosis.',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Cari penyakit atau topik jagung',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Bersihkan',
                        onPressed: () => setState(_controller.clear),
                      ),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: ExternalReferenceService.quickTopics.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final topic = ExternalReferenceService.quickTopics[i];
                  final selected =
                      topic.toLowerCase() == _activeQuery.toLowerCase();
                  return ChoiceChip(
                    label: Text(topic),
                    selected: selected,
                    selectedColor: AppColors.greenSoft,
                    onSelected: (_) => _search(topic),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<RefMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: RefMode.pengertian,
                  label: Text('Pengertian'),
                  icon: Icon(Icons.menu_book_outlined),
                ),
                ButtonSegment(
                  value: RefMode.penanganan,
                  label: Text('Penanganan'),
                  icon: Icon(Icons.healing_outlined),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (v) {
                setState(() => _mode = v.first);
                _load();
              },
            ),
            if (_mode == RefMode.pengertian) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: RefPlatform.values.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final p = RefPlatform.values[i];
                    return FilterChip(
                      label: Text(p.label),
                      selected: _platforms.contains(p),
                      selectedColor: AppColors.greenSoft,
                      onSelected: (_) => _togglePlatform(p),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              ..._results.map(_buildPlatformSection),
          ],
        ),
      ),
    );
  }

  Widget _buildPlatformSection(RefPlatformResult r) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            r.title ?? r.platform.label,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            r.desc ?? r.platform.desc,
            style: const TextStyle(color: AppColors.inkSoft, fontSize: 13),
          ),
          const SizedBox(height: 8),
          if (r.error != null)
            _notice(Icons.wifi_off, r.error!)
          else if (r.items.isEmpty)
            _notice(Icons.search_off,
                'Tidak ada hasil untuk "$_activeQuery" di platform ini.')
          else
            ...r.items.map(_buildCard),
        ],
      ),
    );
  }

  Widget _notice(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.inkSoft),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }

  Widget _buildCard(RefItem item) {
    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _open(item.url),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.thumbnailUrl != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    item.thumbnailUrl!,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    if (item.subtitle.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          item.subtitle,
                          style: const TextStyle(
                              color: AppColors.inkSoft, fontSize: 13),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      item.summary,
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, height: 1.4),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.meta,
                            style: const TextStyle(
                                color: AppColors.green,
                                fontSize: 12,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                        const Icon(Icons.open_in_new,
                            size: 16, color: AppColors.green),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
