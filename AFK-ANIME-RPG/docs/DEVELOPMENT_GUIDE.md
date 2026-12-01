# Chạy và kiểm tra local

1. Cài Node.js 22.12+ hoặc 24 LTS và pnpm theo phiên bản khóa ở `package.json`. Cài PostgreSQL và Redis bản phát triển. Trên Windows có thể dùng [PostgreSQL từ EDB](https://www.postgresql.org/download/windows/) và [Redis trong WSL hoặc Memurai Developer](https://redis.io/docs/latest/operate/oss_and_stack/install/install-redis/install-redis-on-windows/).
2. Tạo database riêng, sao chép `.env.example` thành `.env` và điền thông số. Tạo JWT secret với `node -e "console.log(require('node:crypto').randomBytes(48).toString('base64url'))"`.
3. Chạy `pnpm install --frozen-lockfile --store-dir .runtime/pnpm-store`, `pnpm prepare:dev`, `pnpm db:migrate`, `pnpm db:seed` và `pnpm dev`.
4. Mở game ở cổng 5173 và admin ở cổng 5174. API dùng cổng 3000. Nếu đổi PORT thì Vite đọc PORT ở thư mục gốc, hoặc có thể đặt `VITE_PROXY_TARGET`.

| Biến                                  | Giá trị                                                      |
| ------------------------------------- | ------------------------------------------------------------ |
| NODE_ENV, HOST, PORT                  | Chế độ, địa chỉ listen và cổng API                           |
| DATABASE_URL                          | PostgreSQL, URL-encode mật khẩu có ký tự đặc biệt            |
| REDIS_URL                             | URI `redis://` hoặc `rediss://`                              |
| JWT_SECRET                            | Tối thiểu 32 byte, giữ bí mật                                |
| GAME_ORIGINS                          | Danh sách origin phân cách bằng dấu phẩy                     |
| SEED_ADMIN_EMAIL, SEED_ADMIN_PASSWORD | Tài khoản tùy chọn, chỉ dùng khi seed phát triển             |
| TEST_DATABASE_URL                     | Schema PostgreSQL riêng có tên kết thúc bằng `_test`         |
| VITE_PROXY_TARGET                     | Đích proxy dev/preview, tùy chọn                             |
| VITE_API_ORIGIN                       | Origin API sẵn sàng CORS, mặc định dùng cùng origin          |
| BROWSER_CHANNEL                       | Kênh Chromium đã cài khi chạy kiểm thử trình duyệt, tùy chọn |

`pnpm typecheck`, `pnpm lint`, `pnpm test` và `pnpm build` kiểm tra workspace. Tích hợp dùng PostgreSQL và Redis thật. Đặt `TEST_DATABASE_URL` trỏ đến schema riêng và chạy migration với `DATABASE_URL` tạm thời bằng giá trị kiểm thử. PowerShell:

```powershell
pnpm exec dotenv -e .env -- node scripts/migrate-test.mjs
pnpm test:integration
```

Để chạy kiểm tra trình duyệt, bật cả API, game web và admin, seed tài khoản admin, sử dụng Edge đã có trên Windows hoặc cài Chromium bằng `pnpm exec playwright install chromium`, rồi chạy `pnpm test:browser`. Kiểm thử browser phải trỏ vào môi trường phát triển vì nó tạo một tài khoản thử ngẫu nhiên.

Nếu health báo database down, kiểm tra dịch vụ, URL và mật khẩu. Nếu Redis down, kiểm tra cổng và URI bằng lệnh ping của Redis. Nếu đăng nhập chạy ở trình duyệt bị chặn, kiểm tra origin và dùng đồng nhất `127.0.0.1` thay vì trộn với `localhost`. Kiểm tra Redis-compatible Windows trực tiếp trên cổng loopback. Production cần HTTPS và một reverse proxy chuyển tiếp `/api` và `/socket.io`, dùng credential riêng và không chạy seed phát triển.

Sau khi đổi Prisma schema trên Windows, dừng API trước khi tạo lại Prisma Client để DLL đang dùng được giải phóng. Các lệnh kiểm tra và build tự dùng lại Prisma Client đã tạo khi schema khớp.

## Khởi động lại bản thử trên máy Windows đã chuẩn bị

Bản thử này dùng PostgreSQL và Memurai chạy cục bộ, lưu trong `.runtime`. Nếu cổng 55432 hoặc 56379 đang chạy, bỏ qua lệnh khởi động dịch vụ tương ứng. Chạy từ thư mục `AFK-ANIME-RPG`.

```powershell
& .\.runtime\pgsql\bin\pg_ctl.exe -D .runtime/postgres-data -l .runtime/postgres.log -o "-h 127.0.0.1 -p 55432" start
$redis = (Resolve-Path .runtime/memurai/tools/memurai.exe).Path
$config = (Resolve-Path .runtime/redis-local.conf).Path
Start-Process -FilePath $redis -ArgumentList ('"' + $config + '"') -WindowStyle Hidden
pnpm dev
```
