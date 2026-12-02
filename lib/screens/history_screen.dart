// lib/screens/history_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/utils/currency_formatter.dart';
import '../providers/history_provider.dart';
import '../providers/profile_provider.dart';
import 'qr_result_screen.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(historyProvider.notifier).refresh());
  }

  String _formatDate(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final year = dt.year;
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$day/$month/$year • $hour:$minute';
  }

  void _showBillDetail(String billId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final bills = ref.watch(historyProvider);
          final idx = bills.indexWhere((b) => b.id == billId);
          if (idx == -1) return const SizedBox.shrink();
          final bill = bills[idx];

          final friends = ref.watch(friendsProvider);
          final friendNames = {for (final f in friends) f.id: f.name};
          final perPerson = bill.calculatePerPerson();

          return DraggableScrollableSheet(
            initialChildSize: 0.75,
            maxChildSize: 0.92,
            minChildSize: 0.45,
            expand: false,
            builder: (_, scrollController) => Column(
              children: [
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    children: [
                      Text(
                        bill.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatDate(bill.createdAt),
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 13,
                        ),
                      ),
                      const Divider(height: 24),
                      const Text(
                        'Chi tiết các món:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...bill.items.map((item) {
                        final sharedNames = item.sharedByIds
                            .map((id) => friendNames[id] ?? 'Thành viên')
                            .join(', ');
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (sharedNames.isNotEmpty)
                                      Text(
                                        'Chia cho: $sharedNames',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Text(
                                CurrencyFormatter.format(item.price),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      if (bill.taxAndFee > 0 || bill.discount > 0) ...[
                        const Divider(height: 20),
                        if (bill.taxAndFee > 0)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Thuế / Phí phục vụ:'),
                              Text('+${CurrencyFormatter.format(bill.taxAndFee)}'),
                            ],
                          ),
                        if (bill.discount > 0)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Giảm giá:'),
                              Text('-${CurrencyFormatter.format(bill.discount)}'),
                            ],
                          ),
                      ],
                      const Divider(height: 24),
                      const Text(
                        'Thanh toán từng người (chạm để đánh dấu):',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (perPerson.isEmpty)
                        const Text(
                          'Không có dữ liệu phân chia người tham gia.',
                          style: TextStyle(color: Colors.grey),
                        )
                      else
                        ...perPerson.entries.map((entry) {
                          final personId = entry.key;
                          final name =
                              friendNames[personId] ?? 'Thành viên đã xóa';
                          final isPaid = bill.paidPersonIds.contains(personId);
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            elevation: 0,
                            color: isPaid
                                ? Colors.green.shade50
                                : Colors.grey.shade100,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(
                                color: isPaid
                                    ? Colors.green.shade300
                                    : Colors.grey.shade300,
                              ),
                            ),
                            child: CheckboxListTile(
                              dense: true,
                              activeColor: Colors.teal,
                              value: isPaid,
                              title: Text(
                                name,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  decoration: isPaid
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(
                                isPaid ? 'Đã trả' : 'Chưa trả',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isPaid
                                      ? Colors.green.shade700
                                      : Colors.deepOrange,
                                ),
                              ),
                              secondary: Text(
                                CurrencyFormatter.format(entry.value),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: isPaid ? Colors.green : Colors.teal,
                                ),
                              ),
                              onChanged: (_) {
                                ref
                                    .read(historyProvider.notifier)
                                    .togglePersonPaid(bill.id, personId);
                              },
                            ),
                          );
                        }),
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Tổng cộng:',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            CurrencyFormatter.format(bill.grandTotal),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.teal,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => QrResultScreen(historyBill: bill),
                            ),
                          );
                        },
                        icon: const Icon(Icons.qr_code_2),
                        label: const Text(
                          'Hiện mã QR chuyển khoản',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bills = ref.watch(historyProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch sử chia bill'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          if (bills.isNotEmpty)
            IconButton(
              tooltip: 'Xóa tất cả lịch sử',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Xóa toàn bộ lịch sử?'),
                    content: const Text(
                        'Hành động này sẽ xóa vĩnh viễn tất cả hóa đơn đã lưu.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Hủy'),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          ref.read(historyProvider.notifier).clearAll();
                          Navigator.pop(ctx);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Xóa hết'),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
      body: bills.isEmpty
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history_toggle_off, size: 64, color: Colors.grey),
                  SizedBox(height: 12),
                  Text(
                    'Chưa có hóa đơn nào được lưu',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: bills.length,
              itemBuilder: (context, index) {
                final bill = bills[index];
                final totalParticipants = bill.totalParticipantsCount;
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _showBillDetail(bill.id),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 10, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Hàng 1: Icon + Tên hóa đơn + Ngày giờ
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                backgroundColor: Colors.teal.shade50,
                                child: const Icon(
                                  Icons.receipt,
                                  color: Colors.teal,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      bill.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_formatDate(bill.createdAt)} • ${bill.items.length} món',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                          // Hàng 2: Trạng thái trả tiền bên trái + Số tiền & 2 nút bên phải
                          Row(
                            children: [
                              if (totalParticipants > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: bill.isAllPaid
                                        ? Colors.green.shade50
                                        : Colors.orange.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: bill.isAllPaid
                                          ? Colors.green.shade300
                                          : Colors.orange.shade300,
                                    ),
                                  ),
                                  child: Text(
                                    bill.isAllPaid
                                        ? 'Đã tất toán'
                                        : 'Còn ${bill.unpaidCount}/$totalParticipants chưa trả',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: bill.isAllPaid
                                          ? Colors.green.shade700
                                          : Colors.deepOrange,
                                    ),
                                  ),
                                ),
                              const Spacer(),
                              Text(
                                CurrencyFormatter.format(bill.grandTotal),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.teal,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                tooltip: 'Mở mã QR',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.qr_code,
                                  color: Colors.teal,
                                ),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          QrResultScreen(historyBill: bill),
                                    ),
                                  );
                                },
                              ),
                              IconButton(
                                tooltip: 'Xóa hóa đơn',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.redAccent,
                                  size: 21,
                                ),
                                onPressed: () => ref
                                    .read(historyProvider.notifier)
                                    .deleteBill(bill.id),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}