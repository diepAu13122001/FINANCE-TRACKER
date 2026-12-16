# Phân tích chi phí AI: mua Gemini API hay tự build model

_Ngày 14/12/2026. Giá lấy trực tiếp từ trang chính thức hôm nay (Google AI pricing + deprecations, Runpod pricing). Tỷ giá giả định **1 USD ≈ 26.000 đ**._

## 1. Hiện trạng trong app

| Tính năng dùng AI | Loại input | Token ước tính / lượt |
|---|---|---|
| Nhập giao dịch nhanh, chat | văn bản | ~600 vào, ~150 ra |
| Phân loại đồ dùng | văn bản | ~400 vào, ~100 ra |
| Quét ảnh giá (mới) | 1 ảnh ≤1600px + prompt | ~2.000 vào, ~300 ra |

- Code đang gọi `gemini-2.5-flash`. **Model này đã ngừng từ 01/12/2026**: Google tự chuyển request sang `gemini-3.5-flash-lite` và tính theo giá của model mới.
- Đã sửa: model giờ đổi được bằng biến môi trường `GEMINI_MODEL` (không cần sửa code; có kiểm tra tên model để không chèn được đường dẫn lạ vào URL).
- Hạn mức AI theo gói (đã làm ở backend, `AiQuotaService`): Free 0, Plus 30, Premium 300 lượt/tháng.
- Ảnh giá **không lưu**: AI đọc một lần → thành dữ liệu. Xem lại lịch sử không tốn thêm lượt AI nào.

## 2. Giá Gemini API (bậc trả phí, mỗi 1 triệu token)

| Model | Vào | Ra | Ghi chú |
|---|---|---|---|
| `gemini-3.5-flash-lite` | $0,30 | $2,50 | thay thế mặc định cho 2.5-flash |
| `gemini-2.5-flash-lite` | $0,10 | $0,40 | chưa có ngày ngừng; chỉ cho tài khoản đã từng dùng 2.5 (app đã dùng) |
| `gemini-3-flash-preview` | $0,50 | $3,00 | bản preview |

Bậc trả phí: **Google không dùng dữ liệu để huấn luyện** (bậc miễn phí thì có), nên production phải dùng bậc trả phí vì đây là dữ liệu tài chính.

### Chi phí mỗi lượt

| Lượt | 3.5-flash-lite | 2.5-flash-lite |
|---|---|---|
| Văn bản (600/150) | $0,00056 ≈ **15 đ** | $0,00012 ≈ **3 đ** |
| Quét 1 ảnh (2.000/300) | $0,00135 ≈ **35 đ** | $0,00032 ≈ **8 đ** |

### Chi phí mỗi người dùng / tháng (trường hợp xấu nhất: dùng hết hạn mức và toàn là quét ảnh)

| Gói | Hạn mức | 3.5-flash-lite | 2.5-flash-lite |
|---|---|---|---|
| Plus (399k trọn đời) | 30 | ~1.050 đ | ~250 đ |
| Premium (799k trọn đời) | 300 | ~10.500 đ | ~2.500 đ |

Thực tế người dùng thường chỉ dùng 10–30% hạn mức, nên chi phí trung bình còn ~1/5 số trên.

**Gói trọn đời có hòa vốn không?** Premium 799k trả hết chi phí AI trong trường hợp xấu nhất khoảng **76 tháng (6 năm)** với 3.5-flash-lite, và hơn 25 năm với 2.5-flash-lite. Ở mức dùng thường (~20%) thì hơn 30 năm. → Hạn mức hằng tháng là thứ bảo vệ biên lợi nhuận của gói trọn đời. Không nên bỏ.

## 3. Tự build model

### 3a. Huấn luyện model từ đầu
Không khả thi: cần hàng trăm triệu tới hàng tỷ token tiếng Việt có gán nhãn, hàng nghìn giờ GPU (hàng triệu USD) và đội ML riêng. **Loại.**

### 3b. Tinh chỉnh (fine-tune) model mở rồi tự host
Ví dụ một model mở đọc được ảnh, cỡ 7–8B tham số (dòng Qwen-VL, Gemma…), tinh chỉnh cho ảnh giá sàn TMĐT Việt Nam và câu nhập giao dịch tiếng Việt.

**Chi phí làm một lần**

| Việc | Thời gian | Tiền |
|---|---|---|
| Thu thập + gán nhãn 2.000–3.000 ảnh/câu mẫu | 2–3 tuần | 0 đ nếu tự làm, 10–20 triệu nếu thuê |
| Tinh chỉnh LoRA (vài lần thử) | 1 tuần | ~20–50 giờ GPU A40/L40S ≈ $15–55 ≈ 0,4–1,5 triệu |
| Viết lớp phục vụ (vLLM), đo độ chính xác, ráp vào backend | 2–3 tuần | — |
| **Tổng** | **5–8 tuần** của 1 dev | **~1–20 triệu** |

**Chi phí chạy hằng tháng (giá Runpod hôm nay)**

| GPU | Giá/giờ | Bật 24/7 (730 giờ) |
|---|---|---|
| RTX A5000 24GB | $0,27 | ~$197 ≈ **5,1 triệu/tháng** |
| A40 48GB | $0,59 | ~$431 ≈ **11,2 triệu/tháng** |
| L40S 48GB | $1,09 | ~$796 ≈ **20,7 triệu/tháng** |

Chưa kể: một GPU là một điểm hỏng duy nhất (cần thêm GPU dự phòng hoặc fallback), theo dõi vận hành, cập nhật model khi giao diện các sàn đổi, và thời gian khởi động nguội nếu dùng serverless để tiết kiệm.

### 3c. Điểm hòa vốn
GPU rẻ nhất (5,1 triệu/tháng) ÷ 35 đ/lượt ảnh = **~146.000 lượt/tháng**.
Tương đương **~490 người Premium dùng hết hạn mức**, hoặc **~2.400 người Premium dùng ở mức thường**. Nếu so với 2.5-flash-lite (8 đ/lượt) thì điểm hòa vốn gấp ~4 lần: ~640.000 lượt/tháng.

## 4. So sánh tổng hợp

| Tiêu chí | Gemini API | Tự fine-tune + host |
|---|---|---|
| Thời gian đưa vào dùng | Đã chạy | 5–8 tuần |
| Chi phí cố định | 0 đ | 5–21 triệu/tháng |
| Chi phí biến đổi | 3–35 đ/lượt | ~0 đ |
| Độ chính xác đọc ảnh tiếng Việt | Tốt ngay | Phải tự đo; dễ kém hơn lúc đầu |
| Vận hành | Google lo | Tự lo (GPU, dự phòng, cập nhật) |
| Rủi ro | Google đổi/ngừng model (vừa xảy ra), đổi giá | GPU hỏng, độ chính xác trôi |
| Riêng tư | Bậc trả phí không dùng để huấn luyện | Dữ liệu ở lại hạ tầng của mình |

## 5. Khuyến nghị

1. **Dùng tiếp Gemini API.** Ở quy mô hiện tại tự host đắt hơn hàng chục lần.
2. **Đặt `GEMINI_MODEL=gemini-2.5-flash-lite` trên Railway** (rẻ hơn ~4 lần so với model Google đang tự chuyển sang), rồi kiểm tra chất lượng quét ảnh bằng 10–20 ảnh thật. Nếu độ chính xác chưa đạt thì dùng `gemini-3.5-flash-lite`. Đổi model không cần deploy code.
3. **Giữ hạn mức hằng tháng** (30/300) vì nó giới hạn rủi ro chi phí của gói trọn đời.
4. **Theo dõi số lượt thật** qua bảng `ai_usage` (đã có). Xét lại việc tự host khi đều đặn vượt **~150.000 lượt/tháng**, hoặc khi có yêu cầu dữ liệu không được rời hạ tầng.
5. Khi đó, bước trung gian rẻ hơn là gọi model mở qua nhà cung cấp tính tiền theo token (không phải tự giữ GPU), rồi mới tự host.
