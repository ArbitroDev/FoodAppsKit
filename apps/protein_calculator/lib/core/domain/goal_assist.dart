/// Daily goal suggested on the first launch from the weight, the activity
/// and the aim, in grams of protein per kilo of body weight.
///
/// The table starts at 1.0 g/kg, which also covers people over 65, and
/// stops at 2.2 g/kg, the top of the intakes found satisfactory for a
/// healthy adult. The need grows with training, and is higher while eating
/// less to lose fat than while building muscle, where about 1.6 g/kg is
/// enough.
library;

/// How active the user is, from the bottom of its slider to the top.
enum ActivityLevel { low, moderate, high, veryHigh }

/// What the user aims for, from the bottom of its slider to the top.
enum BodyGoal { stayFit, loseFat, recomposition, buildMuscle }

/// Weights accepted, in whole kilos.
const minAssistWeight = 30;
const maxAssistWeight = 250;

/// Highest goal suggested, so that a heavy weight does not give an
/// excessive one: it is also the top of the shaker on that screen.
const maxAssistedGoal = 200.0;

const _perKilo = {
  ActivityLevel.low: [1.0, 1.2, 1.2, 1.2],
  ActivityLevel.moderate: [1.2, 1.5, 1.5, 1.4],
  ActivityLevel.high: [1.4, 1.8, 1.8, 1.6],
  ActivityLevel.veryHigh: [1.6, 2.2, 2.2, 2.0],
};

/// Grams of protein per kilo of body weight for [activity] and [goal].
double proteinPerKilo(ActivityLevel activity, BodyGoal goal) =>
    _perKilo[activity]![goal.index];

/// Whether [kg] is between [minAssistWeight] and [maxAssistWeight].
bool isValidAssistWeight(int kg) =>
    kg >= minAssistWeight && kg <= maxAssistWeight;

/// Whether to remind that protein alone builds no muscle: the aim includes
/// building some, with little or no sport.
bool needsResistanceTraining(ActivityLevel activity, BodyGoal goal) =>
    activity == ActivityLevel.low &&
    (goal == BodyGoal.recomposition || goal == BodyGoal.buildMuscle);

/// A suggested daily goal.
class SuggestedGoal {
  const SuggestedGoal({
    required this.grams,
    required this.perKilo,
    required this.capped,
  });

  /// Grams of protein per day, rounded to 5 g.
  final double grams;

  /// Grams per kilo shown with it: the one of the table, or the real one
  /// once [capped].
  final double perKilo;

  /// Whether the goal was lowered to [maxAssistedGoal].
  final bool capped;
}

/// Goal for [weightKg] kilos, [activity] and [goal], rounded to 5 g and at
/// most [maxAssistedGoal].
SuggestedGoal suggestGoal({
  required int weightKg,
  required ActivityLevel activity,
  required BodyGoal goal,
}) {
  final perKilo = proteinPerKilo(activity, goal);
  final grams = (weightKg * perKilo / 5).round() * 5.0;
  if (grams <= maxAssistedGoal) {
    return SuggestedGoal(grams: grams, perKilo: perKilo, capped: false);
  }
  return SuggestedGoal(
    grams: maxAssistedGoal,
    perKilo: (maxAssistedGoal / weightKg * 10).round() / 10,
    capped: true,
  );
}
