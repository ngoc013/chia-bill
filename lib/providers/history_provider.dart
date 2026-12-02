import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';
import '../core/constants/app_constants.dart';
import '../models/bill_model.dart';

class HistoryNotifier extends Notifier<List<BillModel>> {
  Box get _billsBox => Hive.box(AppConstants.billsBox);

  @override
  List<BillModel> build() {
    return _loadBillsFromHive();
  }

  List<BillModel> _loadBillsFromHive() {
    final bills = <BillModel>[];
    for (final value in _billsBox.values) {
      if (value is Map) {
        bills.add(BillModel.fromMap(Map<dynamic, dynamic>.from(value)));
      }
    }
    bills.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return bills;
  }

  void refresh() {
    state = _loadBillsFromHive();
  }

  Future<void> togglePersonPaid(String billId, String personId) async {
    final raw = _billsBox.get(billId);
    if (raw is! Map) return;

    final bill = BillModel.fromMap(Map<dynamic, dynamic>.from(raw));
    final updatedPaidIds = List<String>.from(bill.paidPersonIds);

    if (updatedPaidIds.contains(personId)) {
      updatedPaidIds.remove(personId);
    } else {
      updatedPaidIds.add(personId);
    }

    final updatedBill = bill.copyWith(paidPersonIds: updatedPaidIds);
    await _billsBox.put(billId, updatedBill.toMap());
    state = [
      for (final b in state)
        if (b.id == billId) updatedBill else b,
    ];
  }

  Future<void> deleteBill(String billId) async {
    await _billsBox.delete(billId);
    state = state.where((b) => b.id != billId).toList();
  }

  Future<void> clearAll() async {
    await _billsBox.clear();
    state = [];
  }
}

final historyProvider = NotifierProvider<HistoryNotifier, List<BillModel>>(() {
  return HistoryNotifier();
});