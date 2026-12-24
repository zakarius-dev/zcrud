import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_intl/zcrud_intl.dart';
import 'package:zcrud_screen/zcrud_screen.dart';

import 'erp_demo_data.dart';

/// Démo « Écran ERP » : un [ZCrudScreen] **déclaré**, sur la grille de données
/// injectée à la racine de l'app.
///
/// Colonnes, cellules, recherche et formulaire viennent du seul schéma
/// ([demoOrderFields]). L'écran ajoute ce qu'un schéma ne dit pas : les onglets
/// par état, le tri par défaut, un geste métier et la teinte des retards.
class ErpDemoScreen extends StatefulWidget {
  /// Construit la démo.
  const ErpDemoScreen({super.key});

  @override
  State<ErpDemoScreen> createState() => _ErpDemoScreenState();
}

class _ErpDemoScreenState extends State<ErpDemoScreen> {
  final DemoOrderRepository _repository = DemoOrderRepository(demoOrders());
  final ZcrudRegistry _registry = buildDemoOrderRegistry();

  @override
  void dispose() {
    _repository.dispose();
    super.dispose();
  }

  void _deliver(BuildContext context, DemoOrder order) => _repository.save(
        DemoOrder.fromMap(<String, dynamic>{
          ...order.toMap(),
          'status': 'delivered',
          'late': false,
        }),
      );

  @override
  Widget build(BuildContext context) => ZcrudScope.derive(
        context,
        // Nombres groupés et localisés, en grille comme en fiche.
        numberDisplayFormatter: const ZIntlNumberDisplayFormatter(),
        child: ZCrudScreen<DemoOrder>(
          title: 'Commandes',
          source: ZCrudSource<DemoOrder>.repository(_repository),
          registry: _registry,
          acl: const ZAllowAllAcl(),
          layout: const ZListDataGridLayout(),
          query: const ZListQueryPolicy.legacySearch(
            sort: <ZSort>[ZSort('reference')],
            // Le jeu tient en mémoire : le tri au clic d'en-tête est offert.
            paginationMode: ZListPaginationMode.inMemory,
          ),
          columnPolicy: const ZColumnPolicy(
            overrides: <String, ZColumnOverride>{
              'amount': ZColumnOverride(
                currency: ZCurrencyFormat(
                  fallbackCode: 'XOF',
                  decimalDigits: 2,
                ),
              ),
            },
          ),
          tabs: <ZListTab>[
            const ZListTab(labelKey: 'Toutes'),
            for (final status in demoOrderStatuses)
              ZListTab(
                labelKey: status.label,
                baseFilters: <ZFilter>[
                  ZFilter('status', ZFilterOp.eq, status.value),
                ],
              ),
          ],
          rowActionsPresentation: ZRowActionsPresentation.menu,
          rowActions: <ZRowAction<DemoOrder>>[
            ZRowAction<DemoOrder>(
              id: 'deliver',
              labelKey: 'Marquer livrée',
              icon: Icons.local_shipping_outlined,
              requiredPermission: ZCrudAction.update,
              onInvoke: _deliver,
            ),
          ],
          rowColor: (context, order) => order.late
              ? ZRowTint(
                  Theme.of(context).colorScheme.errorContainer,
                  semanticLabel: 'En retard',
                )
              : null,
        ),
      );
}
