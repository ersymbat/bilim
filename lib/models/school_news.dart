enum NewsStatus {
  draft,
  published,
  unpublished;

  String get apiValue => name.toUpperCase();

  String get label => switch (this) {
    draft => 'Жоба',
    published => 'Жарияланған',
    unpublished => 'Жарияланбаған',
  };

  static NewsStatus fromApi(String? value) => NewsStatus.values.firstWhere(
    (status) => status.apiValue == value,
    orElse: () => published,
  );
}

class NewsAttachment {
  const NewsAttachment({
    required this.id,
    required this.fileName,
    required this.url,
  });

  final String id;
  final String fileName;
  final String url;
}

class SchoolNews {
  const SchoolNews({
    required this.id,
    required this.title,
    required this.body,
    this.status = NewsStatus.published,
    this.authorName,
    this.createdAt,
    this.updatedAt,
    this.publishedAt,
    this.attachments = const [],
  });

  final String id;
  final String title;
  final String body;
  final NewsStatus status;
  final String? authorName;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? publishedAt;
  final List<NewsAttachment> attachments;
}
