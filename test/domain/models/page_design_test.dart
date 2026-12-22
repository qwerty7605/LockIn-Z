import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_design.dart';
import 'package:lockin_z/domain/models/page_paper.dart';

void main() {
  final design = PageDesign(
    id: 'a',
    name: 'Cornell notes',
    paper: const PagePaper(
      style: PaperStyle.handwriting,
      spacing: 10,
      color: 0xFFFFF8E1,
      lineColor: 0xFF90CAF9,
    ),
    width: 612,
    height: 936,
    savedAt: DateTime.utc(2026, 12, 22, 9),
  );

  test('is saved and read back as it was', () {
    expect(PageDesign.fromJson(design.toJson()), design);
    expect(design.renamed('Lab').name, 'Lab');
    expect(design.renamed('Lab').paper, design.paper);
  });

  test('reads one that is damaged as none', () {
    final json = design.toJson();
    expect(PageDesign.fromJson(null), isNull);
    expect(PageDesign.fromJson({...json, 'id': ''}), isNull);
    expect(PageDesign.fromJson({...json, 'width': 0}), isNull);
    expect(PageDesign.fromJson({...json, 'savedAt': 'soon'}), isNull);
    expect(PageDesign.fromJson({...json}..remove('name')), isNull);
    expect(
      PageDesign.fromJson({...json, 'style': 'gone'})?.paper.style,
      PaperStyle.blank,
    );
  });
}
