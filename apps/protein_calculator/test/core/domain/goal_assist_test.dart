import 'package:flutter_test/flutter_test.dart';
import 'package:protein_calculator/core/domain/goal_assist.dart';

void main() {
  group('proteinPerKilo', () {
    test('follows the table, from low activity to very high', () {
      const table = {
        ActivityLevel.low: [1.0, 1.2, 1.2, 1.2],
        ActivityLevel.moderate: [1.2, 1.5, 1.5, 1.4],
        ActivityLevel.high: [1.4, 1.8, 1.8, 1.6],
        ActivityLevel.veryHigh: [1.6, 2.2, 2.2, 2.0],
      };
      for (final MapEntry(key: activity, value: row) in table.entries) {
        for (final goal in BodyGoal.values) {
          expect(
            proteinPerKilo(activity, goal),
            row[goal.index],
            reason: '$activity, $goal',
          );
        }
      }
    });

    test('stays between 1.0 and 2.2 g/kg', () {
      for (final activity in ActivityLevel.values) {
        for (final goal in BodyGoal.values) {
          expect(proteinPerKilo(activity, goal), inInclusiveRange(1.0, 2.2));
        }
      }
    });
  });

  group('suggestGoal', () {
    test('gives 90 g for 75 kg, moderate activity, staying fit', () {
      final suggested = suggestGoal(
        weightKg: 75,
        activity: ActivityLevel.moderate,
        goal: BodyGoal.stayFit,
      );
      expect(suggested.grams, 90);
      expect(suggested.perKilo, 1.2);
      expect(suggested.capped, isFalse);
    });

    test('gives 135 g for 75 kg, high activity, losing fat', () {
      final suggested = suggestGoal(
        weightKg: 75,
        activity: ActivityLevel.high,
        goal: BodyGoal.loseFat,
      );
      expect(suggested.grams, 135);
      expect(suggested.perKilo, 1.8);
    });

    test('rounds to the nearest 5 g', () {
      // 62 × 1.2 = 74.4 g.
      expect(
        suggestGoal(
          weightKg: 62,
          activity: ActivityLevel.low,
          goal: BodyGoal.loseFat,
        ).grams,
        75,
      );
      // 71 × 1.0 = 71 g.
      expect(
        suggestGoal(
          weightKg: 71,
          activity: ActivityLevel.low,
          goal: BodyGoal.stayFit,
        ).grams,
        70,
      );
    });

    test('caps the goal at 200 g and gives the real grams per kilo', () {
      // 120 × 2.2 = 264 g.
      final suggested = suggestGoal(
        weightKg: 120,
        activity: ActivityLevel.veryHigh,
        goal: BodyGoal.loseFat,
      );
      expect(suggested.grams, maxAssistedGoal);
      expect(suggested.capped, isTrue);
      expect(suggested.perKilo, 1.7);
    });

    test('is not capped at exactly 200 g', () {
      // 100 × 2.0 = 200 g.
      final suggested = suggestGoal(
        weightKg: 100,
        activity: ActivityLevel.veryHigh,
        goal: BodyGoal.buildMuscle,
      );
      expect(suggested.grams, 200);
      expect(suggested.capped, isFalse);
      expect(suggested.perKilo, 2.0);
    });
  });

  test('accepts weights from 30 to 250 kg', () {
    expect(isValidAssistWeight(29), isFalse);
    expect(isValidAssistWeight(30), isTrue);
    expect(isValidAssistWeight(250), isTrue);
    expect(isValidAssistWeight(251), isFalse);
  });

  test('warns that building muscle needs training at a low activity', () {
    expect(
      needsResistanceTraining(ActivityLevel.low, BodyGoal.buildMuscle),
      isTrue,
    );
    expect(
      needsResistanceTraining(ActivityLevel.low, BodyGoal.recomposition),
      isTrue,
    );
    expect(
      needsResistanceTraining(ActivityLevel.low, BodyGoal.loseFat),
      isFalse,
    );
    expect(
      needsResistanceTraining(ActivityLevel.moderate, BodyGoal.buildMuscle),
      isFalse,
    );
  });
}
