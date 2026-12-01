class CopyResult {
  final String id;
  final String examId;
  final String examTitle;
  final String versionLabel;
  final String lastName;
  final String firstName;
  final String group;
  final double score20;
  final int correctCount;
  final int total;
  final DateTime createdAt;
  final List<List<String>> marked; // cases cochées par question
  final List<List<String>> expected; // corrigé par question
  final String? imagePath; // photo de la copie (null = saisie manuelle)

  const CopyResult({
    required this.id,
    required this.examId,
    required this.examTitle,
    required this.versionLabel,
    required this.lastName,
    required this.firstName,
    required this.group,
    required this.score20,
    required this.correctCount,
    required this.total,
    required this.createdAt,
    required this.marked,
    required this.expected,
    this.imagePath,
  });

  String get fullName => '$lastName $firstName'.trim();

  Map<String, dynamic> toJson() => {
        'id': id,
        'examId': examId,
        'examTitle': examTitle,
        'versionLabel': versionLabel,
        'lastName': lastName,
        'firstName': firstName,
        'group': group,
        'score20': score20,
        'correctCount': correctCount,
        'total': total,
        'createdAt': createdAt.toIso8601String(),
        'marked': marked,
        'expected': expected,
        'imagePath': imagePath,
      };

  factory CopyResult.fromJson(Map<String, dynamic> j) => CopyResult(
        id: j['id'] as String,
        examId: j['examId'] as String,
        examTitle: j['examTitle'] as String,
        versionLabel: j['versionLabel'] as String,
        lastName: j['lastName'] as String,
        firstName: j['firstName'] as String,
        group: j['group'] as String,
        score20: (j['score20'] as num).toDouble(),
        correctCount: j['correctCount'] as int,
        total: j['total'] as int,
        createdAt: DateTime.parse(j['createdAt'] as String),
        marked: [
          for (final l in j['marked'] as List)
            [for (final s in l as List) s as String]
        ],
        expected: [
          for (final l in j['expected'] as List)
            [for (final s in l as List) s as String]
        ],
        imagePath: j['imagePath'] as String?,
      );
}