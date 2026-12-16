# Đưa Finance Tracker lên AWS

Cách làm: **một máy Lightsail chạy Docker Compose**. Toàn bộ app (web, API, Postgres) nằm trên một máy, có HTTPS tự động.

```
Trình duyệt ──https──▶ Caddy ──/api/*──▶ backend ──▶ Postgres
                         └────còn lại──▶ frontend
```

## Chi phí (bảng giá AWS, xem ngày 16/12/2026)

| Khoản | USD/tháng |
|---|---|
| Lightsail Linux 2 GB RAM, 60 GB SSD, có IPv4 (**nên chọn**) | 12 |
| Bản sao lưu snapshot (0,05 USD mỗi GB) | khoảng 1–3 |
| Tên miền | trả riêng theo năm |

- Máy 1 GB (7 USD) quá nhỏ cho Java + Postgres. Khi đông người dùng, nâng lên gói 4 GB (24 USD).
- Tài khoản AWS mới được tặng 100 USD, làm thêm nhiệm vụ được tối đa 200 USD. **Gói Free tự đóng tài khoản sau 6 tháng hoặc khi hết credit**; muốn chạy lâu dài phải nâng lên gói Paid (credit còn lại vẫn dùng được).
- Chưa cần ECS, RDS hay CloudFront: đắt và phức tạp hơn mà app chưa cần. Khi dữ liệu quan trọng hơn, bước nâng cấp đầu tiên là tách Postgres sang database quản lý của Lightsail (từ 15 USD/tháng; gói này không mã hóa dữ liệu, gói 30 USD thì có).

## Bước 0: Dùng khóa mới (làm trước tiên)

Server production phải dùng khóa mới hoàn toàn, không chép lại từ máy cá nhân hay từ Railway:

- `JWT_SECRET` và `DB_PASSWORD`: tạo mới ở bước 4. Nếu Railway vẫn chạy thì đổi cả ở đó.
- Khóa Gemini, payOS, token ngrok: thu hồi khóa cũ và tạo khóa mới ở trang của nhà cung cấp.

## Bước 1: Đưa code lên GitHub

Server lấy code từ GitHub. Code mới đang nằm ở nhánh `feature/family-pricing-reminders` (hai repo con), còn `docker-compose.prod.yml` và thư mục `deploy/` ở repo gốc phải được commit và push. Nên gộp vào `main` trước rồi deploy `main`.

## Bước 2: Tạo máy Lightsail

1. Đăng nhập AWS, bật **MFA** cho tài khoản root. Vào Billing → Budgets, tạo ngân sách 20 USD có email cảnh báo.
2. Mở Lightsail → **Create instance**: vùng **Singapore**, Linux/Unix, **OS Only → Ubuntu 24.04 LTS**, gói **12 USD**. Bật **automatic snapshots**.
3. Tab **Networking** của máy:
   - **Attach static IP** (nếu không, IP đổi khi tắt máy).
   - Firewall: thêm **HTTPS 443**, giữ HTTP 80. Sửa luật SSH 22 thành **Restrict to IP address** (IP nhà bạn) và giữ ô cho phép SSH từ trình duyệt Lightsail. Không mở 5432 hay 8080.
   - Nếu máy có IPv6, sửa cả firewall IPv6 tương tự, hoặc tắt IPv6.
4. Ở nơi quản lý tên miền, tạo bản ghi **A** trỏ `app.ten-mien.vn` về static IP.

Chưa có tên miền? Để thử, dùng `1-2-3-4.sslip.io` (thay bằng IP của bạn, dấu chấm thành gạch ngang).

## Bước 3: Cài Docker

Bấm **Connect using SSH** trong Lightsail. Các lệnh từ đây chạy **trên server**:

```bash
sudo apt-get update && sudo apt-get upgrade -y
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER

# Bộ nhớ ảo 4 GB, vì build Java và web cần nhiều RAM
sudo fallocate -l 4G /swapfile && sudo chmod 600 /swapfile
sudo mkswap /swapfile && sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
```

Đóng cửa sổ SSH rồi mở lại để quyền Docker có hiệu lực. Kiểm tra `docker compose version` phải từ **2.24** trở lên.

## Bước 4: Lấy code và đặt cấu hình

```bash
git clone https://github.com/diepAu13122001/FINANCE-TRACKER.git app
cd app
git clone https://github.com/diepAu13122001/finance-tracker-be.git
git clone https://github.com/diepAu13122001/finance-tracker-fe.git
```

Hai repo con phải clone riêng như trên vì repo gốc không có `.gitmodules`. Nếu chưa gộp vào `main`, thêm `-b <tên-nhánh>` vào từng lệnh.

Tạo `.env` (sửa dòng đầu thành tên miền của bạn):

```bash
DOMAIN=app.ten-mien.vn
umask 077
cat > .env <<END
DOMAIN=$DOMAIN
APP_CORS_ORIGINS=https://$DOMAIN
DB_PASSWORD=$(openssl rand -hex 24)
JWT_SECRET=$(openssl rand -hex 48)
END
nano .env
```

Trong `nano`, thêm khóa nào cần dùng: `GEMINI_API_KEY`, `PAYOS_CLIENT_ID`, `PAYOS_API_KEY`, `PAYOS_CHECKSUM_KEY`, các khóa đăng nhập Google/Facebook/Apple. Bỏ trống thì tính năng đó tắt. Các URL khác tự suy ra từ `DOMAIN`.

> Chép `.env` vào trình quản lý mật khẩu. Đừng đổi `DB_PASSWORD` sau lần chạy đầu: Postgres chỉ đọc nó khi tạo database.

## Bước 5: Chạy

```bash
echo 'COMPOSE_FILE=docker-compose.yml:docker-compose.prod.yml' >> .env
docker compose up -d --build
```

Dòng đầu giúp mọi lệnh `docker compose` sau này tự dùng cấu hình production. Lần build đầu khá lâu. Flyway tự tạo bảng.

Kiểm tra:

```bash
docker compose ps                                        # backend phải "healthy"
docker compose logs --tail 50 backend caddy
curl https://app.ten-mien.vn/api/auth/oauth/providers    # trả về [] hoặc danh sách
```

Rồi mở web, đăng ký một tài khoản, thêm một giao dịch và tải lại trang.

## Bước 6: Việc ở dịch vụ bên ngoài

- **payOS**: đặt webhook là `https://app.ten-mien.vn/api/webhooks/payos`, rồi thử một giao dịch thật số tiền nhỏ.
- **Google / Facebook / Apple** (khi bạn bổ sung): redirect URI là `https://app.ten-mien.vn/api/auth/oauth/google/callback` (tương tự cho `facebook`, `apple`). Xem `OAUTH_SETUP.md`.

## Bước 7: Sao lưu hằng ngày

```bash
bash deploy/backup-db.sh && ls -lh ~/backups
(crontab -l 2>/dev/null; echo "30 19 * * * bash $PWD/deploy/backup-db.sh >> $HOME/backup.log 2>&1") | crontab -
```

Chạy lúc 19:30 UTC (2:30 sáng Việt Nam), giữ 14 ngày. Các file này nằm **trên cùng máy**, nên vẫn cần automatic snapshots ở bước 2, và thỉnh thoảng tải một bản về máy mình.

Khôi phục (**ghi đè dữ liệu hiện tại**):

```bash
docker compose stop backend
docker exec -i ft_postgres pg_restore -U ft_user -d finance_tracker --clean --if-exists --no-owner < ~/backups/TEN_FILE.dump
docker compose start backend
```

## Chuyển dữ liệu từ Railway (nếu cần)

Làm **trước khi chạy backend lần đầu**. Lấy chuỗi kết nối công khai của Postgres trên Railway. Image dưới đây phải cùng phiên bản chính với Postgres của Railway; nếu Railway mới hơn 16, đổi cả image trong `docker-compose.yml` trước khi bắt đầu.

```bash
docker compose up -d postgres
read -rs RAILWAY_URL && export RAILWAY_URL     # dán chuỗi kết nối rồi Enter, không hiện ra màn hình
docker run --rm -e RAILWAY_URL postgres:16-alpine sh -c 'pg_dump "$RAILWAY_URL" -Fc --no-owner --no-acl' > ~/railway.dump
docker exec -i ft_postgres pg_restore -U ft_user -d finance_tracker --no-owner --no-acl < ~/railway.dump
docker compose up -d --build
```

Ngừng ghi dữ liệu trên Railway trước khi dump. Chỉ tắt Railway sau khi đã kiểm tra số liệu trên AWS. Vì JWT secret mới, mọi người phải đăng nhập lại.

## Cập nhật phiên bản

```bash
cd ~/app
bash deploy/backup-db.sh
git pull && git -C finance-tracker-be pull && git -C finance-tracker-fe pull
docker compose up -d --build
docker image prune -f
```

Web gián đoạn ngắn khi backend khởi động lại.

## Khi gặp lỗi

| Triệu chứng | Cách xử lý |
|---|---|
| Không vào được web, Caddy báo lỗi chứng chỉ | DNS chưa trỏ đúng IP, hoặc chưa mở cổng 80/443 |
| Trang báo 502 | Backend đang khởi động hoặc lỗi: `docker compose logs backend` |
| Backend dừng, báo "Cấu hình thanh toán không hợp lệ" | Sai biến payOS trong `.env` |
| Lỗi CORS ở trình duyệt | `APP_CORS_ORIGINS` phải đúng `https://` + tên miền, không có `/` ở cuối |
| Đổi `DOMAIN` mà web vẫn gọi địa chỉ cũ | Build lại: `docker compose up -d --build` (địa chỉ API được ghi vào web lúc build) |
| Build bị "Killed" | Thiếu RAM: kiểm tra swap bằng `free -h` |

**Không chạy `docker compose down -v`**: tùy chọn `-v` xóa toàn bộ database.
