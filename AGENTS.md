# AGENTS.md — Finance Tracker

Hướng dẫn cho AI agent (Claude Code, Copilot, …) làm việc trong repo này.

## Tổng quan

Ứng dụng quản lý tài chính cá nhân (SaaS, 3 gói Free/Plus/Premium) cho thị trường Việt Nam.
Repo gốc là monorepo "vỏ": `finance-tracker-be` và `finance-tracker-fe` là **hai git repo riêng**
(gitlink, không có `.gitmodules`). Commit trong thư mục con phải làm trong repo con đó.

## Công nghệ

| Phần | Công nghệ |
|------|-----------|
| Backend | Java 21, Spring Boot 3.3.5 (Web, Data JPA, Security, Validation, AOP, Cache, Actuator, WebFlux), PostgreSQL 16, Flyway, JJWT 0.12, Lombok, springdoc-openapi, Apache POI, PDFBox, payOS |
| Frontend | React 19, TypeScript 5, Vite 7, Tailwind CSS 4, React Router 7, TanStack Query 5, Zustand, Axios, React Hook Form + Zod, Recharts |
| Test | BE: JUnit 5 + spring-security-test · FE: Vitest + Testing Library + jsdom |
| Hạ tầng | Docker Compose (local), Railway (BE), Vercel (FE), GitHub Actions CI ở từng repo con |

## Cấu trúc

```
finance-tracker/
├── finance-tracker-be/            # Spring Boot (repo riêng)
│   └── src/main/java/com/diepau1312/financeTrackerBE/
│       ├── controller/  service/  repository/  entity/  dto/<domain>/
│       ├── security/  config/  aspect/  annotation/  exception/  util/
│   └── src/main/resources/
│       ├── application.yml, application-local.yml, application-prod.yml
│       └── db/migration/V<n>__<mô_tả>.sql   # Flyway
├── finance-tracker-fe/            # React + Vite (repo riêng)
│   └── src/ components/<domain>/  pages/  services/<x>Service.ts  stores/  hooks/  lib/  types/  utils/  test/
├── docker-compose.yml             # postgres + backend + frontend
├── db_setup.sql                   # script DB thủ công
├── planer/                        # roadmap, yêu cầu, timeline (tài liệu)
└── .env / .env.example            # biến môi trường cho docker-compose
```

## Lệnh thường dùng

```bash
# Toàn bộ bằng Docker (FE :80, BE :8080, Swagger :8080/swagger-ui.html, Postgres :5433)
cp .env.example .env      # rồi điền giá trị
docker-compose up --build

# Backend
cd finance-tracker-be
./mvnw spring-boot:run            # Windows: .\mvnw.cmd spring-boot:run
./mvnw test                       # cần Postgres + biến SPRING_DATASOURCE_*, APP_JWT_SECRET

# Frontend
cd finance-tracker-fe
npm ci
npm run dev        # dev server (cần backend)
npm run dev:mock   # chạy không cần backend, dữ liệu giả, cổng 5174
npm run build      # tsc -b && vite build
npm run lint       # eslint
npm run test:run   # vitest một lần
npx tsc --noEmit   # type check (CI chạy bước này)

# Bảo mật
semgrep scan --config=auto
gitleaks dir .
```

## Quy tắc code

- **Giao diện frontend theo `finance-tracker-fe/DESIGN.md`** (Bento, 5 theme, chế độ Đơn giản/Nâng cao).

- **Backend**: theo lớp controller → service → repository. Controller chỉ nhận/trả DTO, không trả entity.
  DTO đặt trong `dto/<domain>/`. Validate input bằng Bean Validation (`@Valid`). Lỗi đi qua `exception/` (handler chung).
- **Schema DB chỉ đổi bằng migration Flyway mới** (`V<số tiếp theo>__mo_ta.sql`). Không sửa migration đã chạy.
- **Frontend**: gọi API qua `src/services/*Service.ts` (Axios), không gọi trực tiếp trong component.
  Server state dùng TanStack Query, client state dùng Zustand (`stores/`). Form dùng React Hook Form + Zod.
  TypeScript strict, không dùng `any` khi tránh được. Component theo domain trong `components/<domain>/`.
- Tiền tệ: VND, dùng kiểu số chính xác (BE: `BigDecimal`), không dùng `float/double` cho tiền.
- Thêm/sửa logic thì thêm/sửa test tương ứng (BE: `src/test/...`, FE: `src/test/...`).
- Giữ thay đổi nhỏ, đúng phạm vi; không refactor lan rộng nếu không được yêu cầu.
- Comment và tài liệu có thể viết tiếng Việt; tên biến/hàm bằng tiếng Anh.

## Quy tắc bảo mật

- **Không bao giờ commit bí mật**: `.env`, `*.pem`, `railwayVars.txt`, khóa API, JWT secret, mật khẩu DB, khóa payOS.
  Chỉ commit `.env.example` với giá trị giả. Chạy `gitleaks dir .` trước khi commit.
- Không in, log hoặc dán nội dung file bí mật vào chat/issue/PR.
- Mọi endpoint (trừ auth/public, webhook có xác thực chữ ký) phải yêu cầu JWT; kiểm tra quyền sở hữu dữ liệu
  (user chỉ truy cập ví/giao dịch/household của mình) và giới hạn theo gói (Free/Plus/Premium) ở **backend**.
- Truy vấn DB dùng tham số (JPA/`@Query` với `:param`), không nối chuỗi SQL.
- Webhook thanh toán (payOS) phải xác minh chữ ký; không tin dữ liệu số tiền/trạng thái từ client.
- JWT secret ≥ 32 ký tự, lấy từ biến môi trường; không hard-code. Không lưu dữ liệu nhạy cảm trong `localStorage` nếu tránh được.
- CORS chỉ cho phép domain FE đã biết; không dùng `*` ở profile prod.
- Không thêm dependency mới khi chưa cần; ưu tiên phiên bản không có CVE đã biết.
- Không chạy lệnh phá hủy (xóa DB, `git push --force`, xóa volume Docker) khi chưa được hỏi.
