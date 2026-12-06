import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:cornguard_mobile/models/external_reference.dart';

/// Mengambil referensi dari API publik (tanpa API key) langsung dari aplikasi.
/// Tidak lewat backend Django, jadi tidak membebani server.
class ExternalReferenceService {
  ExternalReferenceService._();

  static const _headers = {'User-Agent': 'CornGuardApp/1.0'};

  /// Topik cepat (nama kelas sama dengan hasil /api/diagnose/).
  static const quickTopics = [
    'Bulai',
    'Blight',
    'Common Rust',
    'Gray Leaf Spot',
    'Healthy',
  ];

  static const _terms = <String, _Terms>{
    'bulai': _Terms(
      wikiId: 'Penyakit_bulai',
      wikiEn: 'Downy_mildew',
      gbif: 'Peronosclerospora maydis',
      openalex: 'Peronosclerospora maydis maize downy mildew',
      manageEn: 'downy mildew maize management control fungicide resistant varieties',
      manageId: 'pengendalian penyakit bulai jagung',
    ),
    'blight': _Terms(
      wikiId: 'Hawar_daun',
      wikiEn: 'Northern_corn_leaf_blight',
      gbif: 'Exserohilum turcicum',
      openalex: 'Exserohilum turcicum northern corn leaf blight',
      manageEn: 'northern corn leaf blight management fungicide resistant hybrids',
      manageId: 'pengendalian penyakit hawar daun jagung',
    ),
    'common rust': _Terms(
      wikiId: 'Karat_daun',
      wikiEn: 'Puccinia_sorghi',
      gbif: 'Puccinia sorghi',
      openalex: 'Puccinia sorghi common rust maize',
      manageEn: 'common rust maize management fungicide resistance',
      manageId: 'pengendalian penyakit karat daun jagung',
    ),
    'gray leaf spot': _Terms(
      wikiId: 'Zea_mays',
      wikiEn: 'Corn_grey_leaf_spot',
      gbif: 'Cercospora zeae-maydis',
      openalex: 'Cercospora zeae-maydis gray leaf spot',
      manageEn: 'gray leaf spot maize management fungicide crop rotation',
      manageId: 'pengendalian penyakit bercak daun abu-abu jagung',
    ),
    'healthy': _Terms(
      wikiId: 'Jagung',
      wikiEn: 'Maize',
      gbif: 'Zea mays',
      openalex: 'Zea mays crop health leaf nitrogen',
      manageEn: 'maize crop health management fertilization nitrogen',
      manageId: 'budidaya jagung pemupukan perawatan tanaman',
    ),
  };

  /// Terima nama kelas dari backend ("Common_Rust") maupun teks bebas.
  static _Terms _resolve(String raw) {
    final q = raw.replaceAll('_', ' ').trim();
    final known = _terms[q.toLowerCase()];
    if (known != null) return known;
    final wiki = q.replaceAll(RegExp(r'\s+'), '_');
    return _Terms(
      wikiId: wiki,
      wikiEn: wiki,
      gbif: q,
      openalex: q,
      manageEn: '$q maize management control',
      manageId: 'pengendalian $q jagung',
    );
  }

  /// Ambil semua platform terpilih secara paralel. Satu platform gagal
  /// tidak membatalkan yang lain.
  static Future<List<RefPlatformResult>> fetch(
    String query,
    Set<RefPlatform> platforms, {
    RefMode mode = RefMode.pengertian,
  }) async {
    final t = _resolve(query);

    // Mode Penanganan: jurnal tentang pengendalian (internasional + Indonesia).
    if (mode == RefMode.penanganan) {
      return Future.wait([
        _openalex(
          t.manageEn,
          sort: 'cited_by_count:desc',
          title: 'Riset penanganan (internasional)',
          desc: 'Jurnal tentang pengendalian, fungisida, varietas tahan',
        ),
        _openalex(
          t.manageId,
          title: 'Riset penanganan (Indonesia)',
          desc: 'Publikasi berbahasa Indonesia',
        ),
      ]);
    }

    final order = RefPlatform.values.where(platforms.contains).toList();
    return Future.wait(order.map((p) {
      switch (p) {
        case RefPlatform.wikipedia:
          return _wikipedia(t);
        case RefPlatform.gbif:
          return _gbif(t);
        case RefPlatform.openalex:
          return _openalex(t.openalex, sort: 'cited_by_count:desc');
      }
    }));
  }

  static Future<http.Response?> _tryGet(Uri uri, {int seconds = 8}) async {
    try {
      return await http.get(uri, headers: _headers).timeout(
            Duration(seconds: seconds),
          );
    } catch (_) {
      return null;
    }
  }

  // WIKIPEDIA (ID & EN)
  static Future<RefPlatformResult> _wikipedia(_Terms t) async {
    final langs = [('id', t.wikiId), ('en', t.wikiEn)];
    final responses = await Future.wait(langs.map((l) => _tryGet(Uri.parse(
        'https://${l.$1}.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(l.$2)}'))));

    if (responses.every((r) => r == null)) {
      return const RefPlatformResult(
        platform: RefPlatform.wikipedia,
        error: 'Gagal menghubungi Wikipedia. Periksa koneksi internet.',
      );
    }

    final items = <RefItem>[];
    for (var i = 0; i < responses.length; i++) {
      final r = responses[i];
      if (r == null || r.statusCode != 200) continue;
      try {
        final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        final extract = (d['extract'] as String?) ?? '';
        if (extract.isEmpty) continue;
        final title = (d['title'] as String?) ?? langs[i].$2;
        final page = ((d['content_urls'] as Map?)?['desktop'] as Map?)?['page'];
        items.add(RefItem(
          id: 'wiki-$i-$title',
          platform: RefPlatform.wikipedia,
          title: title,
          subtitle: (d['description'] as String?) ??
              (i == 0 ? 'Wikipedia Indonesia' : 'Wikipedia English'),
          summary: extract,
          meta: i == 0 ? 'Ensiklopedia ID' : 'Ensiklopedia EN',
          url: (page as String?) ??
              'https://${langs[i].$1}.wikipedia.org/wiki/${Uri.encodeComponent(langs[i].$2)}',
          thumbnailUrl: (d['thumbnail'] as Map?)?['source'] as String?,
        ));
      } catch (_) {
        // lewati data yang formatnya tidak terbaca
      }
    }
    return RefPlatformResult(platform: RefPlatform.wikipedia, items: items);
  }

  // GBIF (taksonomi)
  static Future<RefPlatformResult> _gbif(_Terms t) async {
    final r = await _tryGet(Uri.parse(
        'https://api.gbif.org/v1/species/search?q=${Uri.encodeQueryComponent(t.gbif)}&limit=4'));
    if (r == null || r.statusCode != 200) {
      return RefPlatformResult(
        platform: RefPlatform.gbif,
        error: r == null
            ? 'Gagal menghubungi GBIF. Periksa koneksi internet.'
            : 'GBIF membalas HTTP ${r.statusCode}.',
      );
    }
    try {
      final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final results = (d['results'] as List?) ?? const [];
      final items = results.take(4).map<RefItem>((e) {
        final sp = e as Map<String, dynamic>;
        final key = sp['key'];
        final lineage = [sp['kingdom'], sp['phylum'], sp['family']]
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .join(' › ');
        return RefItem(
          id: 'gbif-${key ?? sp['scientificName']}',
          platform: RefPlatform.gbif,
          title: (sp['canonicalName'] ?? sp['scientificName'] ?? t.gbif)
              .toString(),
          subtitle: (sp['scientificName'] ?? '').toString(),
          summary:
              'Klasifikasi: ${lineage.isEmpty ? 'Taksonomi organisme' : lineage}. '
              'Status: ${sp['taxonomicStatus'] ?? 'Terdaftar'}.',
          meta: '${sp['rank'] ?? 'SPECIES'} · GBIF #${key ?? '-'}',
          url: key != null
              ? 'https://www.gbif.org/species/$key'
              : 'https://www.gbif.org/species/search?q=${Uri.encodeQueryComponent(t.gbif)}',
        );
      }).toList();
      return RefPlatformResult(platform: RefPlatform.gbif, items: items);
    } catch (_) {
      return const RefPlatformResult(
        platform: RefPlatform.gbif,
        error: 'Data GBIF tidak dapat dibaca.',
      );
    }
  }

  // OPENALEX (jurnal ilmiah)
  static Future<RefPlatformResult> _openalex(
    String search, {
    String? sort,
    String? title,
    String? desc,
  }) async {
    final sortParam = sort == null ? '' : '&sort=$sort';
    final r = await _tryGet(
      Uri.parse(
          'https://api.openalex.org/works?search=${Uri.encodeQueryComponent(search)}&filter=has_abstract:true&per-page=5$sortParam'),
      seconds: 10,
    );
    if (r == null || r.statusCode != 200) {
      return RefPlatformResult(
        platform: RefPlatform.openalex,
        title: title,
        desc: desc,
        error: r == null
            ? 'Gagal menghubungi OpenAlex. Periksa koneksi internet.'
            : 'OpenAlex membalas HTTP ${r.statusCode}.',
      );
    }
    try {
      final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final results = (d['results'] as List?) ?? const [];
      final items = results.map<RefItem>((e) {
        final w = e as Map<String, dynamic>;
        final authorships = (w['authorships'] as List?) ?? const [];
        final authors = authorships
            .take(2)
            .map((a) => ((a as Map)['author'] as Map?)?['display_name'])
            .whereType<String>()
            .join(', ');
        final loc = w['primary_location'] as Map?;
        final journal =
            (loc?['source'] as Map?)?['display_name'] as String? ?? 'Jurnal';
        final link = (w['doi'] as String?) ??
            (loc?['landing_page_url'] as String?) ??
            (w['id'] as String?) ??
            'https://openalex.org';
        final abs = _abstract(w['abstract_inverted_index'] as Map?);
        return RefItem(
          id: 'oa-${w['id']}',
          platform: RefPlatform.openalex,
          title: (w['title'] as String?) ?? 'Artikel riset',
          subtitle: authors.isEmpty
              ? journal
              : '$authors${authorships.length > 2 ? ' dkk.' : ''}',
          summary: abs.isEmpty ? 'Diterbitkan di $journal.' : abs,
          meta:
              '$journal · ${w['publication_year'] ?? '-'} · ${w['cited_by_count'] ?? 0} sitasi',
          url: link,
        );
      }).toList();
      return RefPlatformResult(
        platform: RefPlatform.openalex,
        title: title,
        desc: desc,
        items: items,
      );
    } catch (_) {
      return RefPlatformResult(
        platform: RefPlatform.openalex,
        title: title,
        desc: desc,
        error: 'Data OpenAlex tidak dapat dibaca.',
      );
    }
  }

  /// OpenAlex menyimpan abstrak sebagai {kata: [posisi,...]}; susun ulang jadi teks.
  static String _abstract(Map? inverted) {
    if (inverted == null || inverted.isEmpty) return '';
    final words = <int, String>{};
    inverted.forEach((word, positions) {
      if (positions is List) {
        for (final p in positions) {
          if (p is int) words[p] = word.toString();
        }
      }
    });
    final keys = words.keys.toList()..sort();
    return keys.map((k) => words[k]!).join(' ');
  }
}

class _Terms {
  final String wikiId;
  final String wikiEn;
  final String gbif;
  final String openalex;
  final String manageEn;
  final String manageId;
  const _Terms({
    required this.wikiId,
    required this.wikiEn,
    required this.gbif,
    required this.openalex,
    required this.manageEn,
    required this.manageId,
  });
}
