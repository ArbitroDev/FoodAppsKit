import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/l10n/app_localizations.dart';

/// Address of Open Food Facts, where the values of the products scanned
/// come from.
const foodFactsAddress = 'world.openfoodfacts.org';

/// Address of the Ciqual table of the Anses, where the values of the common
/// foods come from.
const ciqualAddress = 'ciqual.anses.fr';

/// Card crediting Open Food Facts, as its license asks of the apps using its
/// data. Not a link: its website takes donations, which Google Play reviews
/// may take for a payment outside its billing.
class FoodFactsCredit extends StatelessWidget {
  const FoodFactsCredit({super.key});

  @override
  Widget build(BuildContext context) => _DataSourceCredit(
    icon: LucideIcons.scanBarcode,
    color: AppColors.of(context).scan,
    title: 'Open Food Facts',
    address: foodFactsAddress,
  );
}

/// Card crediting the Ciqual table, as its open license asks. Not a link,
/// like the one of Open Food Facts.
class CiqualCredit extends StatelessWidget {
  const CiqualCredit({super.key});

  @override
  Widget build(BuildContext context) => _DataSourceCredit(
    icon: LucideIcons.apple,
    color: AppColors.of(context).accentText,
    title: AppLocalizations.of(context).ciqualCreditTitle,
    address: ciqualAddress,
  );
}

class _DataSourceCredit extends StatelessWidget {
  const _DataSourceCredit({
    required this.icon,
    required this.color,
    required this.title,
    required this.address,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String address;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, size: 30, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.bodyLarge!.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(address, style: textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
