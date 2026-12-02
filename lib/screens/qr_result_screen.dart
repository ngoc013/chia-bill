import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../core/utils/currency_formatter.dart';
import '../models/bill_model.dart';
import '../providers/history_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/split_bill_provider.dart';
import '../services/vietqr_service.dart';
import 'bank_profile_screen.dart';

class QrResultScreen extends ConsumerStatefulWidget {
  final BillModel? historyBill;

  const QrResultScreen({super.key, this.historyBill});

  @override
  ConsumerState<QrResultScreen> createState() => _QrResultScreenState();
}

class _QrResultScreenState extends ConsumerState<QrResultScreen> {
  String? _sharingPersonId;

  Future<void> _shareQrToSocial({
    required String personId,
    required String personName,
    required String billTitle,
    required double amount,
    required String qrUrl,
    required String bankInfo,
  }) async {
    if (_sharingPersonId != null) return;
    setState(() => _sharingPersonId = personId);

    try {
      final tempDir = await getTemporaryDirectory();
      final filePath =
          '${tempDir.path}/vietqr_${personId}_${DateTime.now().millisecondsSinceEpoch}.png';

      final encodedUrl = Uri.encodeFull(qrUrl);
      await Dio().download(encodedUrl, filePath);

      final message =
          'Chào $personName, gửi bạn bill "$billTitle": ${CurrencyFormatter.format(amount)}.\n'
          'Quét mã QR đính kèm hoặc chuyển khoản tới: $bankInfo';

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath)],
          text: message,
        ),
      );
    } catch (e) {
      debugPrint('Lỗi chia sẻ QR: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi chia sẻ: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _sharingPersonId = null);
      }
    }
  }

  void _copySummary(
    BillModel bill,
    List<dynamic> activeFriends,
    Map<String, double> perPersonTotals,
    String bankInfo,
  ) {
    final buffer = StringBuffer();
    buffer.writeln('🧾 TỔNG KẾT BILL: ${bill.title.toUpperCase()}');
    buffer.writeln('Tổng cộng: ${CurrencyFormatter.format(bill.grandTotal)}');
    buffer.writeln('------------------------');

    for (final friend in activeFriends) {
      final amount = perPersonTotals[friend.id] ?? 0;
      final isPaid = bill.paidPersonIds.contains(friend.id);
      buffer.writeln(
          '• ${friend.name}: ${CurrencyFormatter.format(amount)} ${isPaid ? "(Đã trả ✅)" : ""}');
    }

    buffer.writeln('------------------------');
    buffer.writeln('💳 STK nhận tiền: $bankInfo');

    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã copy tóm tắt bill! Bạn có thể dán ngay vào Zalo.'),
        backgroundColor: Colors.teal,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final histories = ref.watch(historyProvider);
    final BillModel bill;
    if (widget.historyBill != null) {
      final idx = histories.indexWhere((b) => b.id == widget.historyBill!.id);
      bill = idx != -1 ? histories[idx] : widget.historyBill!;
    } else {
      bill = ref.watch(splitBillProvider).currentBill;
    }

    final friends = ref.watch(friendsProvider);
    final bankProfile = ref.watch(userProfileNotifier);
    final perPersonTotals = bill.calculatePerPerson();

    final activeFriends =
        friends.where((f) => (perPersonTotals[f.id] ?? 0) > 0).toList();

    final bankInfo = bankProfile != null
        ? '${bankProfile.bankShortName} - ${bankProfile.accountNumber} (${bankProfile.accountName})'
        : '';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.historyBill != null ? 'QR • ${bill.title}' : 'Mã QR Thanh Toán',
        ),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          if (bankProfile != null && activeFriends.isNotEmpty)
            IconButton(
              tooltip: 'Copy tóm tắt gửi nhóm chat',
              icon: const Icon(Icons.copy_all_rounded),
              onPressed: () => _copySummary(
                bill,
                activeFriends,
                perPersonTotals,
                bankInfo,
              ),
            ),
        ],
      ),
      body: bankProfile == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.account_balance_outlined,
                        size: 64, color: Colors.grey),
                    const SizedBox(height: 16),
                    const Text(
                      'Bạn chưa cài đặt tài khoản ngân hàng nhận tiền!',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Hãy thêm số tài khoản để hệ thống tự động tạo mã VietQR cho từng người.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const BankProfileScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.settings),
                      label: const Text('Cài đặt tài khoản ngay'),
                    ),
                  ],
                ),
              ),
            )
          : activeFriends.isEmpty
              ? const Center(
                  child: Text(
                    'Chưa có thành viên nào được gán món ăn để tính tiền.',
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: activeFriends.length,
                  itemBuilder: (context, index) {
                    final friend = activeFriends[index];
                    final amount = perPersonTotals[friend.id] ?? 0;
                    final isPaid = bill.paidPersonIds.contains(friend.id);
                    final isSharing = _sharingPersonId == friend.id;
                    final description =
                        '${friend.name} tra tien ${bill.title}';

                    final qrUrl = VietqrService.buildQrImageUrl(
                      bankBin: bankProfile.bankBin,
                      accountNumber: bankProfile.accountNumber,
                      amount: amount.round(),
                      description: description,
                      accountName: bankProfile.accountName,
                    );

                    return Card(
                      margin: const EdgeInsets.only(bottom: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: isPaid
                                          ? Colors.green.shade100
                                          : Colors.teal.shade100,
                                      child: Text(
                                        friend.name[0].toUpperCase(),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: isPaid
                                              ? Colors.green
                                              : Colors.teal,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      friend.name,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  CurrencyFormatter.format(amount),
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        isPaid ? Colors.green : Colors.teal,
                                  ),
                                ),
                              ],
                            ),
                            if (widget.historyBill != null) ...[
                              const SizedBox(height: 8),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () {
                                  ref
                                      .read(historyProvider.notifier)
                                      .togglePersonPaid(bill.id, friend.id);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isPaid
                                        ? Colors.green.shade50
                                        : Colors.orange.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isPaid
                                          ? Colors.green.shade300
                                          : Colors.orange.shade300,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isPaid
                                            ? Icons.check_circle
                                            : Icons.radio_button_unchecked,
                                        size: 18,
                                        color: isPaid
                                            ? Colors.green
                                            : Colors.deepOrange,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        isPaid
                                            ? 'Đã thanh toán'
                                            : 'Đánh dấu đã trả',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: isPaid
                                              ? Colors.green.shade700
                                              : Colors.deepOrange,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            const Divider(height: 24),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                qrUrl,
                                height: 240,
                                fit: BoxFit.contain,
                                loadingBuilder:
                                    (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return const SizedBox(
                                    height: 240,
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                },
                                errorBuilder: (context, error, stackTrace) =>
                                    const SizedBox(
                                  height: 120,
                                  child: Center(
                                    child: Text(
                                      'Không tải được ảnh QR. Kiểm tra lại kết nối mạng.',
                                      style: TextStyle(color: Colors.redAccent),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '${bankProfile.bankShortName} • ${bankProfile.accountNumber}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                            Text(
                              'Nội dung: $description',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: isSharing
                                    ? null
                                    : () => _shareQrToSocial(
                                          personId: friend.id,
                                          personName: friend.name,
                                          billTitle: bill.title,
                                          amount: amount,
                                          qrUrl: qrUrl,
                                          bankInfo: bankInfo,
                                        ),
                                icon: isSharing
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.share, size: 18),
                                label: Text(
                                  isSharing
                                      ? 'Đang chuẩn bị ảnh QR...'
                                      : 'Gửi QR qua Zalo / Messenger',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.teal,
                                  side: const BorderSide(color: Colors.teal),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}