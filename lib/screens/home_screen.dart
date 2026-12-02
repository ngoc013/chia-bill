import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../core/utils/currency_formatter.dart';
import '../providers/profile_provider.dart';
import '../providers/split_bill_provider.dart';
import 'bank_profile_screen.dart';
import 'history_screen.dart';
import 'qr_result_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ImagePicker _picker = ImagePicker();
  late final TextEditingController _titleController;
  late final TextEditingController _taxController;
  late final TextEditingController _discountController;

  @override
  void initState() {
    super.initState();
    final currentBill = ref.read(splitBillProvider).currentBill;
    _titleController = TextEditingController(text: currentBill.title);
    _taxController = TextEditingController(
      text: currentBill.taxAndFee > 0
          ? currentBill.taxAndFee.toStringAsFixed(0)
          : '',
    );
    _discountController = TextEditingController(
      text: currentBill.discount > 0
          ? currentBill.discount.toStringAsFixed(0)
          : '',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _taxController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  Future<void> _pickAndScanImage(ImageSource source) async {
    final XFile? image = await _picker.pickImage(
      source: source,
      imageQuality: 85,
    );
    if (image == null) return;

    final bytes = await image.readAsBytes();
    final friendIds = ref.read(friendsProvider).map((f) => f.id).toList();

    await ref.read(splitBillProvider.notifier).scanReceipt(bytes, friendIds);

    final updatedState = ref.read(splitBillProvider);
    if (mounted) {
      if (updatedState.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(updatedState.errorMessage!),
            backgroundColor: Colors.redAccent,
          ),
        );
      } else {
        _titleController.text = updatedState.currentBill.title;
        _taxController.text = updatedState.currentBill.taxAndFee > 0
            ? updatedState.currentBill.taxAndFee.toStringAsFixed(0)
            : '';
        _discountController.text = updatedState.currentBill.discount > 0
            ? updatedState.currentBill.discount.toStringAsFixed(0)
            : '';
      }
    }
  }

  void _showScanOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt, color: Colors.teal),
                title: const Text('Chụp ảnh hóa đơn trực tiếp'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndScanImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: Colors.blue),
                title: const Text('Chọn ảnh từ thư viện'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndScanImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddItemDialog() {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final friends = ref.read(friendsProvider);
    final defaultIds = friends.map((f) => f.id).toList();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thêm món thủ công'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên món',
                hintText: 'VD: Lẩu Thái hải sản',
              ),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: priceCtrl,
              decoration: const InputDecoration(
                labelText: 'Thành tiền (VNĐ)',
                hintText: 'VD: 250000',
              ),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final price = double.tryParse(
                      priceCtrl.text.replaceAll('.', '').replaceAll(',', '')) ??
                  0;
              if (name.isNotEmpty && price > 0) {
                ref
                    .read(splitBillProvider.notifier)
                    .addItem(name, price, defaultIds);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
  }

  void _showAddFriendDialog() {
    final nameCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thêm người tham gia'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(
            labelText: 'Tên bạn bè',
            hintText: 'VD: Minh, Lan...',
          ),
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isNotEmpty) {
                ref.read(friendsProvider.notifier).addFriend(name);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final splitState = ref.watch(splitBillProvider);
    final friends = ref.watch(friendsProvider);
    final bill = splitState.currentBill;
    final perPersonTotals = bill.calculatePerPerson();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chia Bill ăn uống'),
        actions: [
          IconButton(
            tooltip: 'Tạo hóa đơn mới',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.read(splitBillProvider.notifier).resetBill();
              _titleController.text = 'Hóa đơn mới';
              _taxController.clear();
              _discountController.clear();
            },
          ),
          IconButton(
            tooltip: 'Lịch sử chia bill',
            icon: const Icon(Icons.history),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HistoryScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Tài khoản nhận tiền & Bạn bè',
            icon: const Icon(Icons.account_balance_wallet_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BankProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: 'Tên quán / Sự kiện',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (val) =>
                          ref.read(splitBillProvider.notifier).updateTitle(val),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: splitState.isScanning ? null : _showScanOptions,
                    icon: const Icon(Icons.document_scanner_outlined),
                    label: const Text('Quét AI'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Nhóm tham gia:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  TextButton.icon(
                    onPressed: _showAddFriendDialog,
                    icon: const Icon(Icons.person_add_alt_1, size: 18),
                    label: const Text('Thêm người'),
                  ),
                ],
              ),
              if (friends.isEmpty)
                const Text(
                  'Chưa có thành viên nào. Hãy bấm "Thêm người" để bắt đầu.',
                  style: TextStyle(color: Colors.grey),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: friends.map((friend) {
                    final amount = perPersonTotals[friend.id] ?? 0.0;
                    return Chip(
                      avatar: CircleAvatar(
                        child: Text(
                          friend.name.isNotEmpty
                              ? friend.name[0].toUpperCase()
                              : '?',
                        ),
                      ),
                      label: Text(
                          '${friend.name}: ${CurrencyFormatter.format(amount)}'),
                    );
                  }).toList(),
                ),
              const Divider(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Danh sách món (${bill.items.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _showAddItemDialog,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Thêm món'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (bill.items.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  alignment: Alignment.center,
                  child: const Column(
                    children: [
                      Icon(Icons.receipt_long_outlined,
                          size: 48, color: Colors.grey),
                      SizedBox(height: 8),
                      Text(
                        'Bấm "Quét AI" để chụp hóa đơn hoặc "Thêm món" thủ công',
                        style: TextStyle(color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                ...bill.items.map((item) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              Text(
                                CurrencyFormatter.format(item.price),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Colors.teal,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 20, color: Colors.redAccent),
                                onPressed: () => ref
                                    .read(splitBillProvider.notifier)
                                    .removeItem(item.id),
                              ),
                            ],
                          ),
                          if (friends.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: friends.map((friend) {
                                final isSelected =
                                    item.sharedByIds.contains(friend.id);
                                return FilterChip(
                                  label: Text(friend.name),
                                  selected: isSelected,
                                  onSelected: (_) => ref
                                      .read(splitBillProvider.notifier)
                                      .togglePersonForItem(item.id, friend.id),
                                );
                              }).toList(),
                            ),
                          ],
                          if (item.sharedByIds.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                'Mỗi người: ${CurrencyFormatter.format(item.pricePerson)} (${item.sharedByIds.length} người)',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _taxController,
                      decoration: const InputDecoration(
                        labelText: 'Thuế / Phí phục vụ (+)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (val) {
                        final tax = double.tryParse(
                                val.replaceAll('.', '').replaceAll(',', '')) ??
                            0;
                        ref
                            .read(splitBillProvider.notifier)
                            .updateTaxAndDiscount(taxAndFee: tax);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _discountController,
                      decoration: const InputDecoration(
                        labelText: 'Giảm giá / Voucher (-)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (val) {
                        final discount = double.tryParse(
                                val.replaceAll('.', '').replaceAll(',', '')) ??
                            0;
                        ref
                            .read(splitBillProvider.notifier)
                            .updateTaxAndDiscount(discount: discount);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (splitState.isScanning)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text(
                          'AI Gemini đang phân tích hóa đơn...',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 6,
                offset: Offset(0, -2),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tổng thanh toán:',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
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
              ),
              FilledButton.icon(
                onPressed: bill.items.isEmpty
                    ? null
                    : () async {
                        await ref
                            .read(splitBillProvider.notifier)
                            .saveCurrentBillToHistory();
                        if (context.mounted) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const QrResultScreen(),
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.qr_code_2),
                label: const Text('Chốt & Tạo QR'),
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}