# Bật đăng nhập Google / Apple / Facebook

Nhà cung cấp nào **thiếu khóa thì tự tắt**: nút của nó không hiện trên trang đăng nhập. Bật cái nào thì điền khóa cái đó, không cần sửa code.

## Cách hoạt động

```
Nút trên FE ──▶ BE /api/auth/oauth/{provider}/start ──▶ trang đăng nhập của Google/Apple/Facebook
                                                              │
FE /auth/callback#ticket=…  ◀── BE /api/auth/oauth/{provider}/callback ◀┘
        │
        └─▶ POST /api/auth/oauth/exchange {ticket} ──▶ JWT như đăng nhập thường
```

- **Chống giả mạo:** `state` ngẫu nhiên được lưu trong cookie HttpOnly và trong DB (chỉ lưu bản băm). Mỗi state dùng một lần và hết hạn sau 10 phút. Google có thêm PKCE; Google và Apple có thêm `nonce`.
- **Bí mật nằm ở backend:** client secret và token của nhà cung cấp không bao giờ tới trình duyệt. Frontend chỉ nhận một **vé dùng một lần, hạn 60 giây**, đặt sau dấu `#` nên không lọt vào log server.
- **Gộp tài khoản:** email trùng với tài khoản có sẵn thì chỉ gộp khi nhà cung cấp **đã xác minh** email đó. Người mới được tạo tài khoản gói Free (không mật khẩu, có ví mặc định).
- Trong **Cài đặt → Mật khẩu**, người dùng có thể đặt mật khẩu lần đầu, xem các tài khoản đã liên kết và gỡ liên kết. Không gỡ được cách đăng nhập cuối cùng.

## Biến môi trường (Railway / `.env`)

| Biến | Ví dụ |
|---|---|
| `APP_BACKEND_URL` | `https://api.ten-mien.vn` (URL công khai của backend, **phải là https** khi chạy thật) |
| `APP_FRONTEND_URL` | `https://ten-mien.vn` |
| `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` | |
| `FACEBOOK_APP_ID`, `FACEBOOK_APP_SECRET` | (`FACEBOOK_GRAPH_VERSION` mặc định `v23.0`) |
| `APPLE_CLIENT_ID`, `APPLE_TEAM_ID`, `APPLE_KEY_ID`, `APPLE_PRIVATE_KEY` | |

**Redirect URI** cần khai báo ở từng nhà cung cấp:
`{APP_BACKEND_URL}/api/auth/oauth/google/callback` (thay `google` bằng `facebook` / `apple`).

## Google
1. Vào console.cloud.google.com → APIs & Services → **OAuth consent screen**: chọn External, điền tên app và email hỗ trợ. Scope chỉ cần `openid`, `email`, `profile`.
2. **Credentials → Create credentials → OAuth client ID → Web application**.
3. Mục Authorized redirect URIs: thêm `http://localhost:8080/api/auth/oauth/google/callback` (để chạy trên máy) và URI production.
4. Chép Client ID và Client secret vào biến môi trường.
5. Khi còn ở chế độ "Testing", chỉ những email được thêm vào danh sách test user mới đăng nhập được. Bấm **Publish app** khi chạy thật.

## Facebook
1. Vào developers.facebook.com → **Create app**, chọn loại có **Facebook Login**.
2. Facebook Login → Settings → **Valid OAuth Redirect URIs**: thêm URI ở trên. Domain thật bắt buộc **https**. `localhost` thường được chấp nhận khi app còn ở chế độ Development; nếu không, dùng ngrok (repo đã có `ngrok.yml`).
3. App settings → Basic: chép App ID và App Secret. Bổ sung đường dẫn Privacy Policy rồi chuyển app sang **Live**.
4. Quyền `email` và `public_profile` không cần App Review. Tài khoản Facebook không có email đã xác nhận sẽ bị từ chối, và người dùng thấy thông báo "không chia sẻ email".

## Apple (cần Apple Developer Program, 99 USD/năm)
1. developer.apple.com → Certificates, IDs & Profiles → **Identifiers**:
   - App ID: bật **Sign in with Apple**.
   - **Services ID** (ví dụ `vn.ten-mien.web`), đây chính là `APPLE_CLIENT_ID`. Vào Configure: Domains = domain backend, Return URLs = `…/api/auth/oauth/apple/callback`. Apple **không chấp nhận localhost**; khi thử, dùng ngrok với https.
2. **Keys → +** → bật Sign in with Apple → tải file `.p8`. Key ID là `APPLE_KEY_ID`. Team ID (góc trên bên phải) là `APPLE_TEAM_ID`.
3. `APPLE_PRIVATE_KEY` = nội dung file `.p8`, viết trên một dòng với `\n` thay cho xuống dòng. **Không commit file `.p8`.**
4. Apple chỉ gửi tên người dùng ở **lần đăng nhập đầu tiên**. Người dùng có thể chọn "ẩn email"; khi đó email là một địa chỉ `@privaterelay.appleid.com`, vẫn dùng được bình thường.

## Kiểm tra nhanh
```bash
curl http://localhost:8080/api/auth/oauth/providers     # ["google", …] = những nhà cung cấp đã bật
```
Trên `npm run dev:mock`, cả 3 nút đều hiện và đăng nhập giả, không cần khóa.
