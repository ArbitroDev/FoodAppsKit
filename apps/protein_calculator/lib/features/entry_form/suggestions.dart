import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:food_data/common_foods.dart';
import 'package:food_data/product_name.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/protein_amounts.dart';
import 'package:protein_calculator/core/domain/product_kind.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/foods/common_foods_provider.dart';
import 'package:protein_calculator/core/providers.dart';

/// Most suggestions shown under the name field.
const maxSuggestions = 6;

/// A suggestion under the name field: a product of the user, or a common
/// food.
sealed class Suggestion {
  const Suggestion();
}

final class ProductSuggestion extends Suggestion {
  const ProductSuggestion(this.product);

  final Product product;
}

final class FoodSuggestion extends Suggestion {
  const FoodSuggestion(this.food);

  final CommonFood food;
}

/// Whether [product] can be an ingredient of a recipe: a food, not a recipe
/// nor creatine, and not a product of creatine alone, whose protein of zero
/// an ingredient refuses.
bool isIngredient(Product product) =>
    product.kind == ProductKind.product &&
    product.amount != const DirectAmount(0);

/// How well the normalized name [nameKey] matches the normalized [query] and
/// its [words]: 0 when the name starts with it, 1 when it holds it whole, 2
/// when it holds each word, in any order, so that a word left out ("blanc
/// poulet" for "Blanc de poulet") or swapped still finds it; null otherwise.
int? _matchRank(String nameKey, String query, List<String> words) {
  if (nameKey.startsWith(query)) return 0;
  if (nameKey.contains(query)) return 1;
  if (words.length > 1 && words.every(nameKey.contains)) return 2;
  return null;
}

/// Products, then common foods, whose name holds [query], or each of its
/// words: names starting with it first, then those holding it whole, see
/// [_matchRank]; then the most used products, and the foods by name. A food
/// with the name of a product is left out: the product of the user wins.
/// Without [includeRecipes], for the ingredients of a recipe, only the
/// products that can be one, see [isIngredient].
List<Suggestion> matchSuggestions({
  required String query,
  required List<Product> products,
  required List<CommonFood> foods,
  required String languageCode,
  bool includeRecipes = true,
}) {
  final key = productNameKey(query);
  if (key.isEmpty) return const [];
  final words = key.split(' ');
  // The creatine product has its own line in the products tab: an entry of
  // creatine alone needs no name.
  products = [
    for (final product in products)
      if (product.kind != ProductKind.creatine &&
          (includeRecipes || isIngredient(product)))
        product,
  ];

  final matchingProducts =
      [
        for (final product in products)
          if (_matchRank(product.nameKey, key, words) case final rank?)
            (rank: rank, product: product),
      ]..sort((a, b) {
        final rank = a.rank.compareTo(b.rank);
        if (rank != 0) return rank;
        final uses = b.product.useCount.compareTo(a.product.useCount);
        return uses != 0
            ? uses
            : a.product.nameKey.compareTo(b.product.nameKey);
      });
  final productKeys = {for (final p in products) p.nameKey};
  final matchingFoods =
      [
        for (final food in foods)
          if (productNameKey(food.name(languageCode)) case final foodKey
              when !productKeys.contains(foodKey))
            if (_matchRank(foodKey, key, words) case final rank?)
              (rank: rank, key: foodKey, food: food),
      ]..sort((a, b) {
        final rank = a.rank.compareTo(b.rank);
        return rank != 0 ? rank : a.key.compareTo(b.key);
      });
  return [
    for (final p in matchingProducts) ProductSuggestion(p.product),
    for (final f in matchingFoods) FoodSuggestion(f.food),
  ].take(maxSuggestions).toList();
}

/// Suggestions for the name typed, see [matchSuggestions].
final entrySuggestionsProvider = Provider.autoDispose
    .family<List<Suggestion>, ({String query, String languageCode})>(
      (ref, args) => matchSuggestions(
        query: args.query,
        products: ref.watch(productsProvider).value ?? const [],
        foods: ref.watch(commonFoodsProvider).value ?? const [],
        languageCode: args.languageCode,
      ),
    );
