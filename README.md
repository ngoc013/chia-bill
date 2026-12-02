# Chia Bill AI - Ứng dụng Chia Tiền & Thanh Toán VietQR Thông Minh

Ứng dụng di động phát triển bằng **Flutter**, giúp tự động hóa quá trình chia hóa đơn ăn uống bằng **Google Gemini Vision AI**, tính toán chi phí công bằng theo tỷ lệ và tạo mã **VietQR** cá nhân hóa cho từng thành viên.

---

## Tính năng nổi bật

- **Quét hóa đơn thông minh (AI OCR):** Chụp ảnh hoặc chọn ảnh hóa đơn từ thư viện; tích hợp **Google Gemini API** để tự động trích xuất tên quán, danh sách món ăn, giá tiền, thuế/phí (VAT) và giảm giá dưới dạng dữ liệu có cấu trúc (JSON).
- **Chia tiền công bằng theo tỷ lệ (Pro-rata):** Cho phép gán từng món ăn cho một hoặc nhiều người. Thuế/phí và giảm giá được phân bổ tự động theo đúng tỷ lệ giá trị món ăn của từng người thay vì chia đều cào bằng.
- **Tạo mã VietQR động & Chia sẻ nhanh:** Tự động sinh mã QR chuyển khoản riêng cho từng thành viên (kèm sẵn số tiền và nội dung chuyển khoản), hỗ trợ **gửi thẳng ảnh QR qua Zalo/Messenger** hoặc sao chép nhanh bản tóm tắt hóa đơn.
- **Lưu trữ lịch sử & Đối soát thanh toán:** Lưu trữ toàn bộ hóa đơn cục bộ (offline-first) bằng **Hive**, hỗ trợ theo dõi và đánh dấu trạng thái *Đã trả / Chưa trả* cho từng người.

---

## Công nghệ sử dụng

- **Framework:** Flutter & Dart
- **State Management:** Riverpod
- **Local Storage:** Hive
- **Networking:** Dio
- **AI & Payment Integration:** Google Gemini API, VietQR API
- **Utilities:** `share_plus`, `path_provider`, `image_picker`

---

## Giao diện ứng dụng

<p align="center">
  <img src="giaodien/giaodien_quetbill.png" width="165" />
  <img src="giaodien/giaodien_chiatien.png" width="165" />
  <img src="giaodien/giaodien_taomaqr.png" width="165" />
  <img src="giaodien/giaodien_lichsu.png" width="165" />
  <img src="giaodien/giaodien_taikhoan_banbe.png" width="165" />
</p>

---

## Hướng dẫn cài đặt & Chạy dự án

1. **Clone repository:**
   ```bash
   git clone [https://github.com/ngoc013/chia-bill.git](https://github.com/ngoc013/chia-bill.git)
   cd chia-bill
   ```

2. **Cài đặt các thư viện phụ thuộc:**
   ```bash
   flutter pub get
   ```

3. **Cấu hình API Key:**
   - Mở file `lib/services/gemini_service.dart` và điền **Google Gemini API Key** của bạn vào biến cấu hình.

4. **Chạy ứng dụng:**
   ```bash
   flutter run
   ```