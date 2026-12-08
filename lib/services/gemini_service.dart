import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../models/bill_item_model.dart';

class ParsedBillResult {
  final String title;
  final List<BillItemModel> items;
  final double taxAndFee;
  final double discount;
  final bool isReceipt;

  ParsedBillResult({
    required this.title,
    required this.items,
    required this.taxAndFee,
    required this.discount,
    required this.isReceipt,
  });
}

class ReceiptValidationException implements Exception {
  final String message;

  const ReceiptValidationException(this.message);

  @override
  String toString() => message;
}

class GeminiService {
  final Dio _dio = Dio();
  static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const List<String> _fallbackModels = [
    'gemini-3.8-flash',
    'gemini-3.5-flash-lite',
    'gemini-2.5-flash',
    'gemini-2.5-pro',
  ];

  Future<ParsedBillResult> parseReceiptImage(Uint8List imageBytes) async {
    if (_apiKey.isEmpty) {
      throw Exception('Chưa nạp GEMINI_API_KEY!');
    }

    final String base64Image = base64Encode(imageBytes);

    const String prompt = '''
Bạn là chuyên gia đọc hóa đơn (bill) ăn uống, mua sắm tại Việt Nam.
Hãy phân tích hình ảnh hóa đơn này và trích xuất thông tin dưới dạng JSON thuần túy (KHÔNG dùng markdown ```json).

Cấu trúc JSON bắt buộc:
{
      "isReceipt": true,
  "title": "Tên quán ăn hoặc cửa hàng (nếu không thấy thì ghi 'Hóa đơn ăn uống')",
  "items": [
    {
      "name": "Tên món ăn (gộp số lượng vào tên nếu có, VD: '2x Trà đào')",
      "price": 50000
    }
  ],
  "taxAndFee": 0,
  "discount": 0
}

Quy tắc quan trọng:
1. "isReceipt" chỉ được true khi ảnh thực sự là hóa đơn, biên lai hoặc phiếu thanh toán có các dòng hàng hóa/dịch vụ và số tiền. Ảnh chụp màn hình vẫn có thể là hóa đơn hợp lệ nếu nội dung hiển thị rõ các dòng hàng và số tiền. Nếu là ảnh người, cảnh vật, menu không kèm giá đã thanh toán, hợp đồng, căn cước, tin nhắn, hoặc ảnh không liên quan thì đặt isReceipt=false và items=[].
2. Không suy đoán hoặc tự tạo hóa đơn khi không có bằng chứng rõ ràng trên ảnh.
3. "price" là TỔNG THÀNH TIỀN của dòng món đó (đơn giá x số lượng), kiểu số nguyên/thực (VD: 150000, không có dấu chấm/phẩy hay chữ đ).
4. Không đưa các dòng "Tổng cộng", "Thành tiền", "Tiền khách đưa", "Tiền thừa" vào danh sách "items".
5. "taxAndFee" là tổng tiền VAT, thuế, phí phục vụ (nếu không có để 0).
6. "discount" là tổng tiền giảm giá, voucher, khuyến mãi (luôn để số dương, không có để 0).
7. Nếu không chắc chắn đây là hóa đơn hợp lệ, đặt isReceipt=false.
''';

    String lastErrorMsg = '';

    for (final model in _fallbackModels) {
      final String url =
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$_apiKey';
      try {
        final response = await _dio.post(
          url,
          options: Options(headers: {'Content-Type': 'application/json'}),
          data: {
            'contents': [
              {
                'parts': [
                  {'text': prompt},
                  {
                    'inline_data': {
                      'mime_type': 'image/jpeg',
                      'data': base64Image,
                    },
                  },
                ],
              },
            ],
            'generationConfig': {
              'responseMimeType': 'application/json',
              'temperature': 0.1,
            },
          },
        );

        final rawText =
            response.data['candidates'][0]['content']['parts'][0]['text']
                as String;
        final cleanJson = rawText
            .replaceAll('```json', '')
            .replaceAll('```', '')
            .trim();
        final Map<String, dynamic> decoded = jsonDecode(cleanJson);

        final bool isReceipt = decoded['isReceipt'] == true;
        final List<dynamic> rawItems = decoded['items'] ?? [];
        final List<BillItemModel> parsedItems = [];

        for (int i = 0; i < rawItems.length; i++) {
          if (rawItems[i] is! Map) continue;
          final itemMap = Map<String, dynamic>.from(rawItems[i] as Map);
          final price = (itemMap['price'] as num?)?.toDouble() ?? 0.0;
          if (price <= 0) continue;
          parsedItems.add(
            BillItemModel(
              id: '${DateTime.now().millisecondsSinceEpoch}_$i',
              name: itemMap['name']?.toString() ?? 'Món ${i + 1}',
              price: price,
            ),
          );
        }

        if (!isReceipt || parsedItems.isEmpty) {
          throw const ReceiptValidationException(
            'Ảnh này không phải hóa đơn hợp lệ. Vui lòng chọn ảnh có các dòng hàng hóa hoặc dịch vụ.',
          );
        }

        return ParsedBillResult(
          title: decoded['title']?.toString() ?? 'Hóa đơn ăn uống',
          items: parsedItems,
          taxAndFee: (decoded['taxAndFee'] as num?)?.toDouble() ?? 0.0,
          discount: (decoded['discount'] as num?)?.toDouble() ?? 0.0,
          isReceipt: isReceipt,
        );
      } on DioException catch (e) {
        final statusCode = e.response?.statusCode;
        lastErrorMsg =
            e.response?.data?['error']?['message']?.toString() ??
            'Mã lỗi ${e.response?.statusCode ?? e.type.name}: ${e.error ?? e.message}';

        if (statusCode == 503 || statusCode == 429 || statusCode == 404) {
          await Future.delayed(const Duration(milliseconds: 500));
          continue;
        }
        throw Exception('Lỗi gọi AI Gemini: $lastErrorMsg');
      } on ReceiptValidationException {
        rethrow;
      } catch (e) {
        throw Exception('Không thể đọc dữ liệu từ hóa đơn: $e');
      }
    }

    throw Exception('Lỗi gọi AI Gemini: $lastErrorMsg');
  }
}
