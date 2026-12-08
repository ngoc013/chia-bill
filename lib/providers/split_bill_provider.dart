import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';

import '../core/constants/app_constants.dart';
import '../models/bill_item_model.dart';
import '../models/bill_model.dart';
import '../services/gemini_service.dart';

class SplitBillState {
  final BillModel currentBill;
  final bool isScanning;
  final String? errorMessage;

  const SplitBillState({
    required this.currentBill,
    this.isScanning = false,
    this.errorMessage,
  });

  SplitBillState copyWith({
    BillModel? currentBill,
    bool? isScanning,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SplitBillState(
      currentBill: currentBill ?? this.currentBill,
      isScanning: isScanning ?? this.isScanning,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class SplitBillNotifier extends Notifier<SplitBillState> {
  final GeminiService _geminiService = GeminiService();

  @override
  SplitBillState build() {
    return SplitBillState(
      currentBill: BillModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: 'Hóa đơn mới',
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> scanReceipt(
    Uint8List imageBytes,
    List<String> defaultFriendIds,
  ) async {
    state = state.copyWith(isScanning: true, clearError: true);

    try {
      final result = await _geminiService.parseReceiptImage(imageBytes);

      if (!result.isReceipt || result.items.isEmpty) {
        throw const FormatException(
          'Ảnh này không phải hóa đơn hợp lệ. Vui lòng chọn ảnh có các dòng hàng hóa hoặc dịch vụ.',
        );
      }

      final itemsWithDefaultPeople = result.items
          .map((item) => item.copyWith(sharedByIds: defaultFriendIds))
          .toList();

      final scannedBill = BillModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: result.title,
        createdAt: DateTime.now(),
        items: itemsWithDefaultPeople,
        taxAndFee: result.taxAndFee,
        discount: result.discount,
      );

      state = state.copyWith(currentBill: scannedBill, isScanning: false);
    } catch (e) {
      state = state.copyWith(
        isScanning: false,
        errorMessage: e
            .toString()
            .replaceAll('Exception: ', '')
            .replaceAll('FormatException: ', ''),
      );
    }
  }

  void updateTitle(String newTitle) {
    state = state.copyWith(
      currentBill: state.currentBill.copyWith(title: newTitle),
    );
  }

  void addItem(String name, double price, List<String> initialSharedIds) {
    if (name.trim().isEmpty || price <= 0) return;

    final newItem = BillItemModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name.trim(),
      price: price,
      sharedByIds: initialSharedIds,
    );

    final updatedItems = [...state.currentBill.items, newItem];
    state = state.copyWith(
      currentBill: state.currentBill.copyWith(items: updatedItems),
    );
  }

  void removeItem(String itemId) {
    final updatedItems = state.currentBill.items
        .where((item) => item.id != itemId)
        .toList();
    state = state.copyWith(
      currentBill: state.currentBill.copyWith(items: updatedItems),
    );
  }

  void togglePersonForItem(String itemId, String personId) {
    final updatedItems = state.currentBill.items.map((item) {
      if (item.id != itemId) return item;

      final currentIds = List<String>.from(item.sharedByIds);
      if (currentIds.contains(personId)) {
        currentIds.remove(personId);
      } else {
        currentIds.add(personId);
      }
      return item.copyWith(sharedByIds: currentIds);
    }).toList();

    state = state.copyWith(
      currentBill: state.currentBill.copyWith(items: updatedItems),
    );
  }

  void updateTaxAndDiscount({double? taxAndFee, double? discount}) {
    state = state.copyWith(
      currentBill: state.currentBill.copyWith(
        taxAndFee: taxAndFee ?? state.currentBill.taxAndFee,
        discount: discount ?? state.currentBill.discount,
      ),
    );
  }

  void resetBill() {
    state = SplitBillState(
      currentBill: BillModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: 'Hóa đơn mới',
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> saveCurrentBillToHistory() async {
    final billsBox = Hive.box(AppConstants.billsBox);
    await billsBox.put(state.currentBill.id, state.currentBill.toMap());
  }
}

final splitBillProvider = NotifierProvider<SplitBillNotifier, SplitBillState>(
  () {
    return SplitBillNotifier();
  },
);
