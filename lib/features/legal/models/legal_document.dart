import 'package:equatable/equatable.dart';

/// Which in-app legal document to show — also its `/legal/<slug>` route
/// segment.
enum LegalDocumentType {
  terms('terms'),
  privacy('privacy');

  const LegalDocumentType(this.slug);

  final String slug;

  static LegalDocumentType? fromSlug(String? slug) {
    for (final type in values) {
      if (type.slug == slug) return type;
    }
    return null;
  }
}

/// A numbered clause (`2.1`, `2.2`, …). [text] supports `**bold**` runs for
/// defined terms; [bullets] render as a roman-numeral sub-list (i., ii., …).
class LegalClause extends Equatable {
  const LegalClause(this.number, this.text, {this.bullets = const []});

  final String number;
  final String text;
  final List<String> bullets;

  @override
  List<Object?> get props => [number, text, bullets];
}

/// A top-level section (`1. About Freshoza`). Either [paragraphs] (plain
/// prose, no clause numbers — used by the Privacy Policy's intro-style
/// sections) or [clauses], or both (paragraphs first).
class LegalSection extends Equatable {
  const LegalSection({
    required this.heading,
    this.paragraphs = const [],
    this.clauses = const [],
  });

  final String heading;
  final List<String> paragraphs;
  final List<LegalClause> clauses;

  @override
  List<Object?> get props => [heading, paragraphs, clauses];
}

class LegalDocument extends Equatable {
  const LegalDocument({
    required this.type,
    required this.title,
    required this.lastUpdated,
    required this.sections,
  });

  final LegalDocumentType type;
  final String title;
  final String lastUpdated;
  final List<LegalSection> sections;

  @override
  List<Object?> get props => [type, title, lastUpdated, sections];
}
