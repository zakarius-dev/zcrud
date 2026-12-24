import 'dart:async';

import 'package:zcrud_core/zcrud_core.dart';

/// Commande : l'entité de la démo « Écran ERP ».
class DemoOrder implements ZEntity {
  /// Construit une commande ; [id] `null` = pas encore enregistrée.
  const DemoOrder({
    required this.id,
    required this.reference,
    this.client = '',
    this.status = 'draft',
    this.amount = 0,
    this.late = false,
  });

  /// Lecture **défensive** : un champ absent ou d'un autre type prend son
  /// défaut, jamais d'exception.
  factory DemoOrder.fromMap(Map<String, dynamic> map) {
    final amount = map['amount'];
    return DemoOrder(
      id: map['id'] as String?,
      reference: '${map['reference'] ?? ''}',
      client: '${map['client'] ?? ''}',
      status: '${map['status'] ?? 'draft'}',
      amount: amount is num ? amount : num.tryParse('$amount') ?? 0,
      late: map['late'] == true,
    );
  }

  @override
  final String? id;

  /// Référence de la commande.
  final String reference;

  /// Nom du client.
  final String client;

  /// Clé d'état, voir [demoOrderStatuses].
  final String status;

  /// Montant de la commande.
  final num amount;

  /// En retard de livraison.
  final bool late;

  @override
  bool get isEphemeral => id == null;

  /// Copie portant l'identité [id].
  DemoOrder withId(String id) => DemoOrder.fromMap(toMap()..['id'] = id);

  /// Valeurs indexées par nom de champ du schéma.
  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'reference': reference,
        'client': client,
        'status': status,
        'amount': amount,
        'late': late,
      };
}

/// États d'une commande.
const List<ZFieldChoice> demoOrderStatuses = <ZFieldChoice>[
  ZFieldChoice(value: 'draft', label: 'Brouillon'),
  ZFieldChoice(value: 'confirmed', label: 'Confirmée'),
  ZFieldChoice(value: 'delivered', label: 'Livrée'),
];

/// Schéma **unique** de la commande : colonnes, cellules, recherche et
/// formulaire en sont dérivés.
const List<ZFieldSpec> demoOrderFields = <ZFieldSpec>[
  ZFieldSpec(name: 'id', type: EditionFieldType.text, isId: true),
  ZFieldSpec(
    name: 'reference',
    type: EditionFieldType.text,
    label: 'Référence',
    searchable: true,
    validators: <ZValidatorSpec>[ZValidatorSpec.required()],
  ),
  ZFieldSpec(
    name: 'client',
    type: EditionFieldType.text,
    label: 'Client',
    searchable: true,
  ),
  ZFieldSpec(
    name: 'status',
    type: EditionFieldType.select,
    label: 'État',
    choices: demoOrderStatuses,
  ),
  ZFieldSpec(name: 'amount', type: EditionFieldType.number, label: 'Montant'),
  ZFieldSpec(name: 'late', type: EditionFieldType.boolean, label: 'En retard'),
];

/// Registre où [DemoOrder] est décrit par son schéma : la seule déclaration
/// dont l'écran assemblé a besoin.
ZcrudRegistry buildDemoOrderRegistry() => ZcrudRegistry()
  ..register<DemoOrder>(
    'demoOrder',
    fromMap: DemoOrder.fromMap,
    toMap: (order) => order.toMap(),
    fieldSpecs: demoOrderFields,
  );

/// Commandes de départ de la démo.
List<DemoOrder> demoOrders([int count = 24]) => <DemoOrder>[
      for (var i = 0; i < count; i++)
        DemoOrder(
          id: 'order-$i',
          reference: 'CMD-${(i * 7) % count + 100}',
          client: const <String>['Atlas', 'Boréal', 'Cèdre', 'Delta'][i % 4],
          status: '${demoOrderStatuses[i % 3].value}',
          amount: 1250.5 * (i + 1),
          late: i % 5 == 0,
        ),
    ];

/// Dépôt **en mémoire** conforme au port : portée de suppression, filtres, tri
/// et recherche honorés, état courant semé à chaque abonnement.
class DemoOrderRepository implements ZRepository<DemoOrder> {
  /// Dépôt peuplé de [seed].
  DemoOrderRepository(Iterable<DemoOrder> seed)
      : _orders = <String, DemoOrder>{for (final o in seed) o.id!: o};

  final Map<String, DemoOrder> _orders;
  final Set<String> _deleted = <String>{};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _nextId = 0;

  List<DemoOrder> _select(ZDataRequest request) {
    final rows = <ZListRow>[
      for (final MapEntry(key: id, value: order) in _orders.entries)
        if (switch (request.deletedScope) {
          ZDeletedScope.aliveOnly => !_deleted.contains(id),
          ZDeletedScope.deletedOnly => _deleted.contains(id),
          ZDeletedScope.includeDeleted => true,
        })
          ZListRow(id: id, cells: order.toMap()),
    ];
    final page = zApplyListRequest(rows, request, schema: demoOrderFields);
    return <DemoOrder>[for (final row in page.rows) _orders[row.id]!];
  }

  ZResult<R> _changed<R>(R value) {
    _changes.add(null);
    return Right<ZFailure, R>(value);
  }

  @override
  Stream<List<DemoOrder>> watchAll() => watch(const ZDataRequest());

  @override
  Stream<List<DemoOrder>> watch(ZDataRequest request) =>
      Stream<List<DemoOrder>>.multi((out) {
        out.add(_select(request));
        final sub = _changes.stream.listen(
          (_) => out.add(_select(request)),
          onDone: out.close,
        );
        out.onCancel = sub.cancel;
      });

  @override
  Future<ZResult<List<DemoOrder>>> getAll({ZDataRequest? request}) async =>
      Right<ZFailure, List<DemoOrder>>(
        _select(request ?? const ZDataRequest()),
      );

  @override
  Future<ZResult<DemoOrder>> getById(String id) async {
    final order = _deleted.contains(id) ? null : _orders[id];
    return order == null
        ? Left<ZFailure, DemoOrder>(ZNotFoundFailure('DemoOrder', id: id))
        : Right<ZFailure, DemoOrder>(order);
  }

  @override
  Future<ZResult<int>> count({ZDataRequest? request}) async =>
      Right<ZFailure, int>(_select(request ?? const ZDataRequest()).length);

  @override
  Future<ZResult<DemoOrder>> save(
    DemoOrder item, {
    String? collectionId,
  }) async {
    final saved = item.id == null ? item.withId('new-${_nextId++}') : item;
    _orders[saved.id!] = saved;
    return _changed(saved);
  }

  @override
  Future<ZResult<Unit>> softDelete(String id) async {
    _deleted.add(id);
    return _changed(unit);
  }

  @override
  Future<ZResult<Unit>> restore(String id) async {
    _deleted.remove(id);
    return _changed(unit);
  }

  @override
  void dispose() => unawaited(_changes.close());
}
