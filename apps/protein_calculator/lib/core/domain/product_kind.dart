/// What a saved product is.
enum ProductKind {
  /// A food, typed or scanned.
  product,

  /// A dish or a meal made of ingredients, see `RecipeIngredients`, whose
  /// values are those of one part.
  recipe,

  /// Creatine taken on its own: the single line the app keeps among the
  /// products while creatine is tracked, see `creatineProductKey`. Its
  /// doses and its daily routine can change, nothing else; it is never
  /// suggested, nor deleted.
  creatine,
}

/// Name key of the creatine product, which no name typed can give.
const creatineProductKey = '\u0001creatine';

/// Name keys no other product can take, see `ProductsDao.isNameTaken`:
/// that of the creatine product, and that of its name, "Créatine" or
/// "Creatine", so that no other line of the products reads as it.
const reservedProductKeys = {creatineProductKey, 'creatine'};

/// Name stored for the creatine product, shown in the language of the phone
/// instead.
const creatineProductName = 'Créatine';
