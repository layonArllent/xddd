class JournalEntry {
  String id;
  String title;
  String content;
  DateTime date;

  JournalEntry({
    required this.id,
    required this.title,
    required this.content,
    DateTime? date,
  }) : date = date ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'date': date.toIso8601String(),
      };

  factory JournalEntry.fromJson(Map<String, dynamic> json) => JournalEntry(
        id: json['id'],
        title: json['title'] ?? '',
        content: json['content'] ?? '',
        date: json['date'] != null ? DateTime.tryParse(json['date']) : null,
      );
}
