import 'bill_item_model.dart';

class BillModel {
  final String id; 
  final String title; 
  final DateTime createdAt; 
  final List<BillItemModel> items; 
  final double taxAndFee; 
  final double discount; 

  const BillModel({
    required this.id,
    required this.title,
    required this.createdAt,
    this.items = const [],
    this.taxAndFee = 0.0,
    this.discount = 0.0,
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

  BillModel copyWith({
    String? id,
    String? title,
    DateTime? createdAt,
    List<BillItemModel>? items,
    double? taxAndFee,
    double? discount,
  }) {
    return BillModel(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      items: items ?? this.items,
      taxAndFee: taxAndFee ?? this.taxAndFee,
      discount: discount ?? this.discount,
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
    );
  }
}