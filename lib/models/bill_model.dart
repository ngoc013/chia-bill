import 'bill_item_model.dart';

class BillModel {
  final String id;
  final String title;
  final DateTime createdAt;
  final List<BillItemModel> items;
  final double taxAndFee;
  final double discount;
  final List<String> paidPersonIds;

  const BillModel({
    required this.id,
    required this.title,
    required this.createdAt,
    this.items = const [],
    this.taxAndFee = 0.0,
    this.discount = 0.0,
    this.paidPersonIds = const [],
  });

  double get subtotal {
    return items.fold(0.0, (sum, item) => sum + item.price);
  }

  double get grandTotal {
    final total = subtotal + taxAndFee - discount;
    return total < 0 ? 0 : total;
  }

  Map<String, double> calculatePerPerson() {
    final Map<String, double> rawTotals = {};

    for (final item in items) {
      if (item.sharedByIds.isEmpty) continue;
      final share = item.pricePerson;
      for (final personId in item.sharedByIds) {
        rawTotals[personId] = (rawTotals[personId] ?? 0.0) + share;
      }
    }

    final double assignedSubtotal =
        rawTotals.values.fold(0.0, (sum, val) => sum + val);

    if (assignedSubtotal == 0) return {};

    final double netAdjustment = taxAndFee - discount;
    final Map<String, double> finalTotals = {};

    rawTotals.forEach((personId, personRawAmount) {
      final ratio = personRawAmount / assignedSubtotal;
      final adjustedAmount = personRawAmount + (netAdjustment * ratio);
      finalTotals[personId] = adjustedAmount < 0 ? 0 : adjustedAmount;
    });

    return finalTotals;
  }

  int get totalParticipantsCount {
    final perPerson = calculatePerPerson();
    return perPerson.values.where((v) => v > 0).length;
  }

  int get unpaidCount {
    final perPerson = calculatePerPerson();
    return perPerson.entries
        .where((e) => e.value > 0 && !paidPersonIds.contains(e.key))
        .length;
  }

  bool get isAllPaid => totalParticipantsCount > 0 && unpaidCount == 0;

  BillModel copyWith({
    String? id,
    String? title,
    DateTime? createdAt,
    List<BillItemModel>? items,
    double? taxAndFee,
    double? discount,
    List<String>? paidPersonIds,
  }) {
    return BillModel(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      items: items ?? this.items,
      taxAndFee: taxAndFee ?? this.taxAndFee,
      discount: discount ?? this.discount,
      paidPersonIds: paidPersonIds ?? this.paidPersonIds,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'createdAt': createdAt.toIso8601String(),
      'items': items.map((e) => e.toMap()).toList(),
      'taxAndFee': taxAndFee,
      'discount': discount,
      'paidPersonIds': paidPersonIds,
    };
  }

  factory BillModel.fromMap(Map<dynamic, dynamic> map) {
    return BillModel(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Hóa đơn',
      createdAt: DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      items: (map['items'] as List<dynamic>? ?? [])
          .map((e) => BillItemModel.fromMap(Map<dynamic, dynamic>.from(e)))
          .toList(),
      taxAndFee: (map['taxAndFee'] as num?)?.toDouble() ?? 0.0,
      discount: (map['discount'] as num?)?.toDouble() ?? 0.0,
      paidPersonIds: (map['paidPersonIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}