# Tinh Hải Ký · AFK Anime RPG

Phase 0 đặt nền cho bản game web. Mở workspace bằng thư mục này. Prototype Godot và tư liệu thiết kế gốc nằm ở thư mục cha.

[Đăng nhập chơi 15 ải Vịnh Triều Đen](http://127.0.0.1:5173/). Chọn Bản Đồ Phiêu Lưu, mở ải rồi bấm Chuẩn bị ra trận. Chọn **Ra trận** để sáu tướng tự giao chiến. Trước trận có thể đổi chỗ hai tướng. Trong trận, chạm địch để tập trung hỏa lực và chạm tên tướng khi đủ 100 nộ để tung tuyệt kỹ. Ở ải 1-5, để tốc độ ×1 và tắt tự dùng tuyệt kỹ nếu muốn tự bấm **Phá Thế** của Kael khi dòng cảnh báo Quét neo xuất hiện. Mỗi chiến thắng nhận vàng và EXP, lần đầu mỗi ải nhận thêm kim cương. Máy chủ lưu tiến độ và số dư theo tài khoản. [Bản khách 5 ải](http://127.0.0.1:5173/?play=bay) lưu trên trình duyệt. Chiến dịch tài khoản bắt đầu ở 1-1 vì bản thử cũ chưa có kết quả được máy chủ xác nhận.

**Rương AFK** mở sau khi tài khoản thắng ải 1-1. Vào Bến Viễn Chinh → Thưởng AFK → Nhận thưởng. Ở ải cao nhất n, rương tích lũy 12 + 3n vàng và 2 + n EXP mỗi phút, kể cả khi đóng game. Mức mới áp dụng từ lúc vượt ải. Rương đầy sau 8 giờ và bắt đầu kỳ mới khi nhận.

| Thành phần                | Thư mục            | Địa chỉ khi chạy local              |
| ------------------------- | ------------------ | ----------------------------------- |
| Game web                  | `apps/game-client` | http://127.0.0.1:5173               |
| API                       | `apps/game-server` | http://127.0.0.1:3000/api/v1/health |
| Trang quản trị            | `apps/admin-panel` | http://127.0.0.1:5174               |
| Worker                    | `apps/worker`      | Tiến trình nền, không mở cổng HTTP  |
| Hợp đồng và cấu hình      | `packages/*`       | Thư viện dùng chung                 |
| PostgreSQL và dữ liệu mẫu | `database`         | Prisma migrations và seed           |

Cài Node.js 22.12+ hoặc 24 LTS, pnpm theo `packageManager`, PostgreSQL và Redis. Sau khi tạo database và chạy Redis, điền các thông số vào bản sao `.env.example` có tên `.env`.

```sh
pnpm install --frozen-lockfile --store-dir .runtime/pnpm-store
pnpm prepare:dev
pnpm db:migrate
pnpm db:seed
pnpm dev
```

Chạy riêng bằng `pnpm dev:client`, `pnpm dev:server`, `pnpm dev:admin` hoặc `pnpm dev:worker`. Dùng tài khoản quản trị khai báo trong `.env` để vào trang quản trị. Thông tin truy cập của người chơi được tạo từ giao diện game.

- [Hướng dẫn phát triển](docs/DEVELOPMENT_GUIDE.md)
- [Thiết kế game](docs/GDD.md)
- [Thông số kỹ thuật](docs/TECHNICAL_SPEC.md)
- [Kiến trúc](docs/ARCHITECTURE.md)
- [Cơ sở dữ liệu](docs/DATABASE.md)
- [API và WebSocket](docs/API_SPEC.md)
- [Cấu hình game](docs/CONFIG_SYSTEM.md)
- [Báo cáo nghiệm thu Phase 0 và Main Hub](docs/PHASE_0_REPORT.md)
