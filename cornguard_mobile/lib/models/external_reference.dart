enum RefPlatform { wikipedia, gbif, openalex }

/// Pengertian = definisi & taksonomi. Penanganan = jurnal tentang pengendalian.
enum RefMode { pengertian, penanganan }

extension RefPlatformX on RefPlatform {
  String get label {
    switch (this) {
      case RefPlatform.wikipedia:
        return 'Wikipedia';
      case RefPlatform.gbif:
        return 'GBIF Taksonomi';
      case RefPlatform.openalex:
        return 'OpenAlex Riset';
    }
  }

  String get desc {
    switch (this) {
      case RefPlatform.wikipedia:
        return 'Ringkasan ensiklopedia ID & EN';
      case RefPlatform.gbif:
        return 'Basis data biodiversitas spesies';
      case RefPlatform.openalex:
        return 'Jurnal & publikasi ilmiah';
    }
  }
}

class RefItem {
  final String id;
  final RefPlatform platform;
  final String title;
  final String subtitle;
  final String summary;
  final String meta;
  final String url;
  final String? thumbnailUrl;

  const RefItem({
    required this.id,
    required this.platform,
    required this.title,
    required this.subtitle,
    required this.summary,
    required this.meta,
    required this.url,
    this.thumbnailUrl,
  });
}

class RefPlatformResult {
  final RefPlatform platform;
  final List<RefItem> items;
  final String? error;

  /// Judul & deskripsi bagian (kalau kosong, pakai label platform).
  final String? title;
  final String? desc;

  const RefPlatformResult({
    required this.platform,
    this.items = const [],
    this.error,
    this.title,
    this.desc,
  });
}
