import 'package:flutter_test/flutter_test.dart';
import 'package:ladysspa_app/data/recommendation.dart';

Map<String, String> _answers({
  required String type,
  required String occasion,
  required String length,
  required String shape,
  required String palette,
  required String finish,
  required String detail,
}) =>
    {
      'type': type,
      'occasion': occasion,
      'length': length,
      'shape': shape,
      'palette': palette,
      'finish': finish,
      'detail': detail,
    };

void main() {
  group('Style Finder recommendation engine', () {
    test('has a consistent library of 12 designs with bundled assets', () {
      expect(kDesignLibrary, hasLength(12));
      expect(kDesignLibrary.map((d) => d.id).toSet().length, 12);
      for (final design in kDesignLibrary) {
        expect(design.colors, hasLength(4));
        expect(design.image, 'assets/designs/${design.id}.png');
        expect(['hands', 'feet'], contains(design.type));
        expect(design.tag.isNotEmpty, isTrue);
        expect(design.detail, inInclusiveRange(1, 3));
        expect(design.palettes, isNotEmpty);
        expect(design.finishes, isNotEmpty);
        expect(design.occasions, isNotEmpty);
        expect(design.lengths, isNotEmpty);
        expect(design.shapes, isNotEmpty);
        expect(design.description.length, greaterThan(40));
      }
      expect(getDesignById('aurora-bloom')?.name, 'Aurora Bloom');
      expect(getDesignById('nope'), isNull);
    });

    final vectors = <String, Map<String, dynamic>>{
      'hands, bride, long, almond, aurora, chrome, maximal': {
        'a': _answers(type: 'hands', occasion: 'bride', length: 'long', shape: 'almond', palette: 'aurora', finish: 'chrome', detail: 'maximal'),
        'top': 'aurora-bloom',
        'score': 100,
      },
      'feet, daily, short, square, nude, french, minimal': {
        'a': _answers(type: 'feet', occasion: 'daily', length: 'short', shape: 'square', palette: 'nude', finish: 'french', detail: 'minimal'),
        'top': 'brisa-nude',
        'score': 100,
      },
      'hands, vacation, medium, coffin, tropics, glitter, maximal': {
        'a': _answers(type: 'hands', occasion: 'vacation', length: 'medium', shape: 'coffin', palette: 'tropics', finish: 'glitter', detail: 'maximal'),
        'top': 'candy-pop',
        'score': 100,
      },
      'feet, vacation, short, oval, tropics, glitter, maximal': {
        'a': _answers(type: 'feet', occasion: 'vacation', length: 'short', shape: 'oval', palette: 'tropics', finish: 'glitter', detail: 'maximal'),
        'top': 'jardin-secreto',
        'score': 100,
      },
      'both, date, medium, coffin, berry, chrome, delicate': {
        'a': _answers(type: 'both', occasion: 'date', length: 'medium', shape: 'coffin', palette: 'berry', finish: 'chrome', detail: 'delicate'),
        'top': 'berry-chrome',
        'score': 100,
      },
      'hands, daily, short, square, nude, gloss, minimal': {
        'a': _answers(type: 'hands', occasion: 'daily', length: 'short', shape: 'square', palette: 'nude', finish: 'gloss', detail: 'minimal'),
        'top': 'cafe-tortuga',
        'score': 97,
      },
      'hands, bride, medium, oval, aurora, chrome, delicate': {
        'a': _answers(type: 'hands', occasion: 'bride', length: 'medium', shape: 'oval', palette: 'aurora', finish: 'chrome', detail: 'delicate'),
        'top': 'aurora-bloom',
        'score': 91,
      },
    };

    vectors.forEach((name, vector) {
      test('documented vector: $name → ${vector['top']} (${vector['score']})', () {
        final result = recommend(Map<String, String>.from(vector['a'] as Map));
        expect(result, hasLength(3));
        expect(result.first.design.id, vector['top']);
        expect(result.first.score, vector['score']);
        expect(result.map((r) => r.design.id).toSet().length, 3);
        expect(result.first.reasons, isNotEmpty);
        expect(result.first.reasons.length, lessThanOrEqualTo(4));
      });
    });

    test('orders by descending score with library order as tie-breaker', () {
      final indexOf = {for (var i = 0; i < kDesignLibrary.length; i++) kDesignLibrary[i].id: i};
      final types = ['hands', 'feet', 'both'];
      final occasions = kOccasionMeta.keys.toList();
      final lengths = kLengthMeta.keys.toList();
      final shapes = kShapeMeta.keys.toList();
      final palettes = kPaletteMeta.keys.toList();
      final finishes = kFinishMeta.keys.toList();
      final details = kDetailMeta.keys.toList();

      var combinations = 0;
      for (final type in types) {
        for (final occasion in occasions) {
          for (final length in lengths) {
            for (final shape in shapes) {
              for (final palette in palettes) {
                for (final finish in finishes) {
                  for (final detail in details) {
                    final recs = recommend(_answers(
                      type: type,
                      occasion: occasion,
                      length: length,
                      shape: shape,
                      palette: palette,
                      finish: finish,
                      detail: detail,
                    ));
                    combinations++;
                    expect(recs, hasLength(3));
                    for (var i = 0; i < 3; i++) {
                      expect(recs[i].score, inInclusiveRange(0, 100));
                      expect(recs[i].reasons, isNotEmpty);
                      expect(recs[i].reasons.length, lessThanOrEqualTo(4));
                      if (i > 0) {
                        final prev = recs[i - 1];
                        final cur = recs[i];
                        final ordered = prev.score > cur.score ||
                            (prev.score == cur.score && indexOf[prev.design.id]! < indexOf[cur.design.id]!);
                        expect(ordered, isTrue, reason: 'wrong order for $type/$occasion/$length/$shape/$palette/$finish/$detail');
                      }
                    }
                    expect(recs.map((r) => r.design.id).toSet().length, 3);
                  }
                }
              }
            }
          }
        }
      }
      expect(combinations, 3 * 4 * 3 * 4 * 5 * 4 * 3);
      expect(combinations, 8640);
    });

    test('keeps dominant preferences aligned with the selected type', () {
      final recs = recommend(_answers(
        type: 'feet',
        occasion: 'date',
        length: 'medium',
        shape: 'oval',
        palette: 'aurora',
        finish: 'gloss',
        detail: 'maximal',
      ));
      expect(recs.any((r) => r.design.type == 'feet'), isTrue);
      expect(recs.first.design.type, 'feet');
    });

    test('explains reasons in the documented priority and caps at 4', () {
      final recs = recommend(_answers(
        type: 'hands',
        occasion: 'bride',
        length: 'long',
        shape: 'almond',
        palette: 'aurora',
        finish: 'chrome',
        detail: 'maximal',
      ));
      final reasons = recs.first.reasons;
      expect(reasons, hasLength(4));
      expect(reasons[0], contains('Rosa aurora'));
      expect(reasons[1], contains('chrome / ojo de gato'));
      expect(reasons[2], contains('novia o evento'));
      expect(reasons[3], contains('manos'));
      expect(recommend(_answers(
        type: 'hands',
        occasion: 'bride',
        length: 'long',
        shape: 'almond',
        palette: 'aurora',
        finish: 'chrome',
        detail: 'maximal',
      )).first.reasons, reasons, reason: 'engine must be deterministic');
    });

    test('suggests combo for both and the design service otherwise', () {
      final feet = _answers(type: 'feet', occasion: 'daily', length: 'short', shape: 'square', palette: 'nude', finish: 'french', detail: 'minimal');
      expect(suggestedServiceFor(feet, getDesignById('brisa-nude')!), 'pedicura-spa');
      final both = Map<String, String>.from(feet)..['type'] = 'both';
      expect(suggestedServiceFor(both, getDesignById('aurora-bloom')!), 'combo-manos-pies');
      final hands = Map<String, String>.from(feet)..['type'] = 'hands';
      expect(suggestedServiceFor(hands, getDesignById('aurora-bloom')!), 'acrilicas');
    });

    test('match labels and answer code round-trip', () {
      expect(matchLabel(100), 'Match casi perfecto');
      expect(matchLabel(95), 'Match casi perfecto');
      expect(matchLabel(94), 'Match increíble');
      expect(matchLabel(85), 'Match increíble');
      expect(matchLabel(84), 'Match ideal');
      expect(matchLabel(70), 'Match ideal');
      expect(matchLabel(69), 'También te puede encantar');

      final answers = _answers(type: 'both', occasion: 'date', length: 'medium', shape: 'coffin', palette: 'berry', finish: 'chrome', detail: 'delicate');
      final code = encodeAnswers(answers);
      expect(code, 'both.date.medium.coffin.berry.chrome.delicate');
      expect(parseAnswerCode(code), answers);
      expect(parseAnswerCode('hands.bride'), isNull);
      expect(parseAnswerCode('hands.bride.long.almond.aurora.chrome.nope'), isNull);
      expect(parseAnswerCode(null), isNull);
    });

    test('combo answers reach every library design as top-1 for some input', () {
      final topIds = <String>{};
      for (final palette in kPaletteMeta.keys) {
        for (final finish in kFinishMeta.keys) {
          for (final occasion in kOccasionMeta.keys) {
            for (final length in kLengthMeta.keys) {
              for (final shape in kShapeMeta.keys) {
                for (final detail in kDetailMeta.keys) {
                  for (final type in ['hands', 'feet']) {
                    topIds.add(recommend(_answers(
                      type: type,
                      occasion: occasion,
                      length: length,
                      shape: shape,
                      palette: palette,
                      finish: finish,
                      detail: detail,
                    )).first.design.id);
                  }
                }
              }
            }
          }
        }
      }
      expect(topIds.length, 12, reason: 'all 12 looks should be reachable');
    });
  });
}
