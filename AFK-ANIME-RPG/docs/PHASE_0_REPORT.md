# Báo cáo Phase 0 và nguyên mẫu Main Hub

## Cấu trúc và phiên bản

Workspace `AFK-ANIME-RPG` gồm bốn app `game-client`, `game-server`, `admin-panel` và `worker`. Năm package dùng chung gồm `shared-types`, `shared-validation`, `game-config`, `game-constants` và `shared-utils`. Workspace cũng có `database`, `docs`, `scripts` và `tests`. Godot nằm ở thư mục cha.

Đã chạy trên Windows với Node.js 24.12.0, pnpm 12.18.0, TypeScript 5.9.3, Phaser 3.90.0, Vite 7.2.7, NestJS 11.1.24, React 19.2.3, Prisma 6.19.0, PostgreSQL 17.12 và Memurai Developer 4.1.7 cho kết nối Redis tương thích. Phiên bản còn lại khóa trong `pnpm-lock.yaml`. PostgreSQL dùng cổng 55432, Redis dùng 56379 và đều chỉ nghe trên loopback trong máy thử.

## Chạy local

| Dịch vụ | Lệnh riêng | Địa chỉ |
| --- | --- | --- |
| Game | `pnpm dev:client` | http://127.0.0.1:5173 |
| API | `pnpm dev:server` | http://127.0.0.1:3000/api/v1/health |
| Quản trị | `pnpm dev:admin` | http://127.0.0.1:5174 |
| Worker | `pnpm dev:worker` | Kết nối Redis, không có cổng HTTP |

`pnpm dev` khởi động cả bốn app. Thông số môi trường và tài khoản seed phát triển nằm trong `.env` cục bộ. [Hướng dẫn thiết lập và chạy lại](DEVELOPMENT_GUIDE.md).

## Nghiệm thu

| Tiêu chí | Kết quả | Bằng chứng |
| --- | --- | --- |
| Cấu trúc monorepo | PASS | 4 app, 5 package, thư mục migration, seed, tài liệu |
| pnpm Workspaces | PASS | Cài 10 workspace project, sinh lockfile, build theo quan hệ phụ thuộc |
| Phaser mở trong trình duyệt | PASS | Chrome tải canvas, chuyển Boot/Preload/Login/Hub và sân thử nghiệm |
| NestJS chạy độc lập | PASS | API cổng 3000 phản hồi ở tiến trình riêng |
| React Admin mở độc lập | PASS | Playwright mở cổng 5174 và đăng nhập bằng seed admin |
| PostgreSQL kết nối | PASS | `SELECT 1` và các thao tác dữ liệu trong Supertest |
| Prisma migration | PASS | `20261130000000_phase0` chạy trên schema `public` và `phase0_test` |
| Redis kết nối | PASS | Memurai trả PONG. Integration test đọc/ghi cache có TTL. Worker báo ready |
| Đăng ký và đăng nhập | PASS | Browser đăng ký, API đăng nhập và từ chối mật khẩu sai |
| Access token và refresh token | PASS | Một lần xoay token thành công khi gửi đồng thời. Logout thu hồi quyền |
| WebSocket | PASS | `/battle` xác thực và phản hồi heartbeat hợp lệ, từ chối khách chưa xác thực |
| Xác thực admin | PASS | Đăng nhập, cấp lại token và đăng xuất |
| Phân quyền admin | PASS | Quyền `dashboard:read` tách tài khoản có/không quyền, audit lưu vào PostgreSQL |
| TypeScript dùng chung | PASS | `pnpm typecheck` toàn workspace |
| Kiểm tra cấu hình | PASS | Vitest chặn ID trùng và tham chiếu lỗi, kiểm tra tỷ lệ đủ 100% và giới hạn theo Job |
| Health theo từng dịch vụ | PASS | API trả 200 với trạng thái PostgreSQL up, Redis up và version |
| Tài liệu biến môi trường | PASS | `.env.example` và Development Guide |
| Kiểm thử tự động | PASS | 9 bài đơn vị, 5 bài tích hợp, 2 bài trình duyệt |
| Production build | PASS | Shared packages, client, API, admin và worker build thành công |
| Không phụ thuộc Docker | PASS | Cài và chạy PostgreSQL, Redis tương thích và bốn app trực tiếp |
| Tài liệu | PASS | GDD, Technical Spec, Architecture, Database, API, Config, Development Guide |
| Main Hub PC và mobile | PASS | Chrome kiểm tra điều hướng bốn màn và chiều rộng 390 px, xem ảnh ở hai kích thước |
| Hồ sơ nhân vật, Campaign, Tháp, AFK và kết quả chiêu mộ thật | NOT IMPLEMENTED | Nguyên mẫu dùng dữ liệu hiển thị. Chưa ghi tiến trình hoặc trả kết quả thật |

Mô hình cơ sở dữ liệu gồm User, Account, PlayerProfile, GameServer, RefreshToken, AdminUser, AdminRole, AdminPermission, AuditLog và GameConfigVersion. Các module API gồm Auth, Users, Players, Config, GameConfig, Database, Redis, Health, WebSocket và Admin. [Chi tiết schema và quan hệ](DATABASE.md).

## Kết nối UI đã kiểm tra

- **Bến Viễn Chinh** có hồ sơ chibi, thanh EXP, tiền tệ, lực chiến, nhân vật chuyển động nhẹ, thông báo, nhiệm vụ và xem trước thưởng AFK. Tướng, Túi đồ, Đội hình, Nhiệm vụ và Thêm đều mở nội dung.
- **Bản Đồ Phiêu Lưu** có ba vùng, đường ải tuần tự, ải thường và boss, khóa theo tiến trình, lực chiến đề xuất và thưởng lần đầu. Nút tự vượt ải lưu tùy chọn trên trình duyệt.
- **Tháp Bóng Tối** có tầng hiện tại và cao nhất, dấu boss mỗi 10 tầng, mốc thưởng, đội hình 6 người và hộp chuẩn bị thử thách. Bảng xếp hạng là dữ liệu mẫu.
- **Thương Hội** có hai banner, xem trước ×1/×10, bảng tỷ lệ F–SSS tải từ API, hạng và giới hạn Job, lịch sử mẫu, pity mẫu và hiệu ứng xem trước. Tiền và lịch sử không thay đổi khi xem.
- **Hạng phiêu lưu** lấy mốc, yêu cầu nhiệm vụ và giới hạn Job từ cấu hình máy chủ. Thử thách Job 4 xuất hiện ở SSS. Giao diện có tiếng Việt và tiếng Anh.

## Giới hạn và Phase 1

Vite cảnh báo gói JavaScript của Phaser vượt 500 KB sau tối ưu. Cảnh họa được nén WebP để giảm tải nền. Redis demo dùng Memurai Developer trên Windows. Rate limiting REST dùng bộ đếm trong tiến trình API đơn. Các kiểm thử browser chạy Chrome desktop và viewport di động, chưa thử trên điện thoại thật.

Ưu tiên Phase 1 là tạo nhân vật với sáu Job 1, lưu hồ sơ và đội hình vào PostgreSQL, đọc tiến trình của tài khoản trong Hub, rồi nối điều kiện nhiệm vụ thăng hạng. Sau đó kết nối Campaign, Tháp, AFK và chiêu mộ với kết quả, ví, pity, lịch sử và giao dịch do máy chủ xử lý.
