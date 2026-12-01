# Chú thích chi tiết từng file mã nguồn (`AFK-ANIME-RPG`)

Tài liệu này giải thích vai trò, hàm/class chính và luồng dữ liệu của từng file trong monorepo `AFK-ANIME-RPG`.

---

## 1. Thư viện dùng chung (`packages/*`)

### `packages/game-constants`
- [`src/index.ts`](../packages/game-constants/src/index.ts):
  - `API_PREFIX = 'api/v1'`, `VERSION = '0.1.0'`, `FORMATION_SIZE = 6`.
  - Thời hạn phiên: `ACCESS_TTL_SECONDS = 900` (15 phút), `REFRESH_TTL_SECONDS = 604800` (7 ngày).
  - `REDIS_NAMESPACES`: `auth`, `player`, `battle`, `afk`, `campaign`, `leaderboard`, `config`.
  - `ADMIN_PERMISSIONS`: `{ dashboard: 'dashboard:read' }`.

### `packages/shared-types`
- [`src/index.ts`](../packages/shared-types/src/index.ts): Định nghĩa toàn bộ hợp đồng kiểu TypeScript giữa Client, Server và Admin:
  - Phản hồi chuẩn `ApiResponse<T>` (`{ data: T } | { error: { code, message } }`), `AuthResult`, `HealthReport`.
  - Kiểu chiến dịch & AFK: `AfkChest`, `AfkSettlement`.
  - Kiểu cấu hình & Gacha: `HeroRank` (`F`–`SSS`), `JobTier` (`1..4`), `RecruitmentRules`, `RecruitmentPreview`, `GameConfig`, `ConfigCategory`.
  - Kiểu dự kiến cho Phase sau: `Player`, `Hero`, `MainCharacter`, `HeroFormation`, `BattleSession`, `BattleCommand`, `BattleEvent`, `Equipment`.

### `packages/shared-validation`
- [`src/index.ts`](../packages/shared-validation/src/index.ts): Các schema Zod nghiêm ngặt (`z.strictObject` chặn trường lạ):
  - Xác thực & Realtime: `email` (chuẩn hóa lowercase, tối đa 254 ký tự), `password` (`12–128` ký tự), `registration`, `credentials`, `heartbeat` (`nonce` `1–64` ký tự).
  - Chiến dịch Vịnh Triều Đen:
    - `bayStart`: `id` UUID, `stage` nguyên `1–15`, `formation` mảng 6 số `0–5` không trùng lặp.
    - `bayFinish`: `id` UUID, `ticks` `0–2701`, `commands` tối đa 720 phần tử thuộc `[tick, 'skill'|'focus'|'auto', value]`.
  - Rương AFK: `afkClaim` yêu cầu `periodStart` nguyên dương.
  - Cấu hình: `gameConfig` (kiểm tra trùng ID, 6 Job 1 khởi đầu, `parentId` phải thuộc bậc `tier - 1`, skill/monster tồn tại, thứ tự ải không trùng) và `recruitmentRules` (kiểm tra thứ tự hạng `F–SSS`, tổng trọng số banner đúng `10.000` điểm cơ bản).

### `packages/shared-utils`
- [`src/index.ts`](../packages/shared-utils/src/index.ts):
  - `toIsometric(col, row, width, height)` và `fromIsometric(x, y, width, height)`: chuyển đổi hai chiều giữa tọa độ ô lưới và tọa độ màn hình 2.5D đẳng cự.
  - `apiUrl(base, path)`: ghép đường dẫn chuẩn `/api/v1/...`.
- [`src/bay-rules.ts`](../packages/shared-utils/src/bay-rules.ts):
  - `heroes`: thông số 6 tướng (Hải Lam, Kael, Sable, Orin, Nera, Lyra) kèm màu và tên tuyệt kỹ song ngữ.
  - `enemies`: thông số 4 loại quái (`raider`, `gunner`, `diver`, `warden`).
  - `waves`: đội hình quái theo từng đợt cho cả 15 ải.
  - `bayStages`: danh sách 15 ải Vịnh Triều Đen (tên song ngữ, lực chiến đề xuất, thưởng vàng, thưởng kim cương lần đầu, và EXP tự tính `120 + stage * 35 + (boss ? 180 : 0)`).
- [`src/bay-combat.ts`](../packages/shared-utils/src/bay-combat.ts):
  - Class `BayCombat` mô phỏng chiến đấu tất định (deterministic) dùng chung ở Client lẫn Server:
    - `StrikeKind` (`'attack' | 'skill' | 'ultimate' | 'heal' | 'sweep'`) và callback `onInterrupt` giúp phía đồ họa phân biệt đúng loại đòn đánh mà không làm thay đổi logic replay.
    - `command(kind, value)`: xử lý lệnh `skill`, `focus`, `auto` (giới hạn 720 lệnh/trận).
    - `use(id)`: thi triển tuyệt kỹ khi tướng còn sống và `rage >= 100`.
    - `act(unit, group)`: cập nhật hồi chiêu, di chuyển theo trục `x`, kỹ năng định kỳ (`technique`), đánh thường/hồi máu của Lyra và cộng nộ.
    - `step()`: chạy 1 tick (`STEP = 1/30`s), điều khiển chu kỳ *Quét neo* của Boss `warden`, kiểm tra chuyển đợt quái hoặc kết thúc trận (`victory` / `defeat` sau 90s).

### `packages/game-config`
- [`src/default.json`](../packages/game-config/src/default.json): Cấu hình phát triển v`0.1.0` gồm 6 Job 1 (`swordsman`, `fighter`, `mage`, `priest`, `archer`, `rogue`) song ngữ `vi`/`en` và các nhánh `reserved` cho phase sau.
- [`src/index.ts`](../packages/game-config/src/index.ts): Export `validateConfig()`, `defaultConfig` và `afkRules` (`capMs = 8h`, `goldBase = 12`, `goldPerStage = 3`, `experienceBase = 2`, `experiencePerStage = 1`).
- [`src/recruitment.json`](../packages/game-config/src/recruitment.json) & [`src/recruitment.ts`](../packages/game-config/src/recruitment.ts):
  - Quy tắc thăng hạng `F → SSS` (mốc cấp `1, 10, 30, 50, 70, 90, 120, 150` và thử thách đặc biệt Job 4 cho `SSS`).
  - Giới hạn hạng tuyển theo Job (`1:'D', 2:'B', 3:'S', 4:'SSS'`).
  - `recruitmentPreview()`: cắt các hạng vượt trần `jobCaps` và phân bổ phần dư lớn nhất (largest remainder) để tổng tỷ lệ từng Job luôn bằng đúng `10.000` điểm cơ bản.

---

## 2. Game Client Web (`apps/game-client`)

- [`index.html`](../apps/game-client/index.html) & [`vite.config.ts`](../apps/game-client/vite.config.ts): Điểm vào HTML (`#game-root`), cấu hình Vite alias `@afk/shared-utils` trỏ thẳng source TS và proxy `/api`, `/socket.io` về backend (`PORT` 3000).
- [`src/main.ts`](../apps/game-client/src/main.ts):
  - Dựng thanh header *Tinh Hải Ký* + nút chuyển ngôn ngữ `vi`/`en`, quản lý state phiên (`user`, `accessToken`) và hàm `accountApi` tự động gọi `auth('refresh')` khi gặp HTTP `401`.
  - Khởi tạo `Phaser.Game` (`Phaser.AUTO`, `Phaser.Scale.RESIZE`) với 6 scene: `BootScene`, `PreloadScene`, `LoginScene`, `MainMenuScene`, `GameWorldScene` (vẽ lưới đẳng cự 6×6 và 2 sprite Kiếm sĩ), và `BayScene`.
- [`src/navigation.ts`](../apps/game-client/src/navigation.ts): Khai báo `SCENES` và bảng chuyển cảnh hợp lệ `edges` + hàm `canNavigate()`.
- [`src/strings.ts`](../apps/game-client/src/strings.ts): Từ điển song ngữ `vi`/`en` cho màn tải, đăng nhập và sân thử nghiệm 2.5D.
- [`src/hub.ts`](../apps/game-client/src/hub.ts): Class `HubUI` render giao diện DOM + modal `<dialog>` cho 9 trang (`hub`, `adventure`, `tower`, `guild`, `heroes`, `inventory`, `formation`, `quests`, `more`) và các hộp thoại (`rank`, `afk`, `event`, `challenge-stage`, `challenge-floor`, `leaderboard`, `history`, `recruit`, `animation`). Quản lý timer polling rương AFK mỗi 4s hoặc 15s và tải tỷ lệ chiêu mộ từ `/config/recruitment`.
- [`src/hub-data.ts`](../apps/game-client/src/hub-data.ts): Dữ liệu mẫu cho Hub (`showcase` Hải Lam Lv.48, 6 thành viên `team`, 3 vùng `regions`, nhiệm vụ ngày, bảng xếp hạng tháp, lịch sử chiêu mộ, mốc tháp).
- [`src/hub-components.ts`](../apps/game-client/src/hub-components.ts): Các helper tạo HTML string (`translator`, `local`, `amount`, `rankTag`, `art`, `meter`, `medal`, `button`, `tile`, `teamStrip`, `dialog`).
- [`src/bay-combat.ts`](../apps/game-client/src/bay-combat.ts): Re-export `BayCombat`, `STEP`, `Fighter`, `Strike` từ `@afk/shared-utils`.
- [`src/bay-data.ts`](../apps/game-client/src/bay-data.ts):
  - Định nghĩa `tactics` (gợi ý chiến thuật cho từng ải 1–15).
  - Class `BaySave`: quản lý tiến độ khách (`localStorage`) hoặc tài khoản (`BayApi`). Ghi nhật ký biên nhận trận chưa gửi vào `localStorage` (`receipt.<uuid>`) và tự đồng bộ lại khi `load()`; lưu `periodStart` rương AFK vào `sessionStorage` để khôi phục nếu đứt kết nối khi nhận thưởng.
- [`src/bay-field.ts`](../apps/game-client/src/bay-field.ts): Class `BayField` chịu trách nhiệm render sân đấu hoạt cảnh đầy đủ trong `BayScene`: nạp và phát **10 spritesheet 6 tư thế** (`idle`, `move`, `attack`, `skill`/`windup`, `ultimate`/`slam`, `hit`) cho 6 tướng, `raider`, `gunner`, `diver`, `warden`; phát **8 spritesheet VFX 4 frame** (`vfx-*`), bóng mờ tốc biến của Sable, icon vỡ giáp `status-broken`, số sát thương/hồi máu bay lên, rung camera khi *Quét neo* hoặc ngắt chiêu, và cảnh báo đỏ xung nhịp cho boss.
- [`src/bay-scene.ts`](../apps/game-client/src/bay-scene.ts): Class `BayScene` điều khiển 3 pha trận đấu (`ready` bố trí 6 ô đội hình kèm chân dung & chọn ải, `playing` chạy vòng lặp bước cố định theo tốc độ `×1/×2/×3`, nút tướng kèm **icon kỹ năng**, công tắc `Hiệu ứng · Đầy đủ / Gọn`, banner **Cut-In tuyệt kỹ** trượt ở mép trên trái đấu trường, `result` gửi kết quả lên server, hiển thị biên nhận & đếm ngược 3s nếu bật *Tự vượt ải*).
- [`src/style.css`](../apps/game-client/src/style.css), [`src/hub.css`](../apps/game-client/src/hub.css), [`src/bay.css`](../apps/game-client/src/bay.css): Giao diện responsive PC/mobile, dùng các ảnh nền `harbor.webp`, `archipelago.webp`, `beacon-dock.webp`.

---

## 3. Máy chủ Backend (`apps/game-server`)

- [`src/main.ts`](../apps/game-server/src/main.ts): Khởi động NestJS (`bodyParser: false` để cấu hình limit riêng), bật shutdown hooks và lắng nghe trên `HOST:PORT`.
- [`src/app.ts`](../apps/game-server/src/app.ts):
  - `AppModule`: nạp đủ 12 module nghiệp vụ/hạ tầng (`Config`, `Database`, `Redis`, `Auth`, `Users`, `Players`, `Bay`, `Afk`, `Health`, `WebSocket`, `Admin`, `GameConfig`) cùng `ThrottlerModule` giới hạn `120 req/phút/IP` cho HTTP (`HttpThrottle`).
  - `configure(app)`: đặt prefix `/api/v1`, bật `helmet`, CORS theo `GAME_ORIGINS`, log thời gian HTTP, giới hạn JSON `16kb`, gắn `HttpErrors` filter và `OriginAdapter` cho Socket.IO.
- [`src/config.ts`](../apps/game-server/src/config.ts): Đọc và kiểm tra chặt `REDIS_URL`, `DATABASE_URL`, `JWT_SECRET` (≥ 32 byte), `PORT`, `GAME_ORIGINS`.
- [`src/auth.ts`](../apps/game-server/src/auth.ts) & [`src/auth.service.ts`](../apps/game-server/src/auth.service.ts):
  - `AuthController` (`/auth/register`, `login`, `refresh`, `logout`) giới hạn `12 req/phút/IP`.
  - `AuthHttp`: kiểm tra `Origin` / `Sec-Fetch-Site`, gắn cookie `HttpOnly`, `SameSite=Lax`, tách riêng tên cookie & đường dẫn cho `PLAYER` (`thk_player_refresh`) và `ADMIN` (`thk_admin_refresh`).
  - `AuthService`: băm mật khẩu Argon2id (`19456` KiB, 2 lượt), chống timing attack bằng `fallback` hash, ký JWT HS256 (15 phút) chứa `sid` gắn với bảng `RefreshToken`, xoay refresh token bằng `updateMany` có điều kiện chống race condition.
- [`src/account-balance.ts`](../apps/game-server/src/account-balance.ts): `lockAccount()` dùng `SELECT id FROM "Account" WHERE "userId" = ... FOR UPDATE` để khóa dòng tài khoản trong transaction PostgreSQL.
- [`src/bay.ts`](../apps/game-server/src/bay.ts): `BayController` (`GET /campaign/bay`, `POST /campaign/bay/start`, `POST /campaign/bay/finish`) — quản lý idempotency theo UUID trận, chạy lại toàn bộ `BayCombat` ở server, kiểm tra thời lượng tối thiểu (tốc độ tối đa ×3, châm chước `150ms`), cập nhật `bayClears`, vàng, EXP và thưởng kim cương lần đầu.
- [`src/afk.ts`](../apps/game-server/src/afk.ts) & [`src/afk-rewards.ts`](../apps/game-server/src/afk-rewards.ts):
  - `accrue()`: tính phần thưởng AFK từng đoạn thời gian theo lịch sử `milestones` (các trận vượt lần đầu có `diamonds > 0`), kẹp trong giới hạn 8 giờ, chia theo `60.000 ms/phút` và trả về số dư `goldRemainder`/`experienceRemainder`.
  - `AfkController`: `GET /afk` và `POST /afk/claim` (khóa dòng `Account`, chống nhận trùng cùng `periodStart`, trả lại biên nhận cũ nếu cùng kỳ đã được nhận).
- [`src/features.ts`](../apps/game-server/src/features.ts):
  - `HealthModule` (`GET /health`): kiểm tra PostgreSQL (`SELECT 1`) và Redis (`PING`) với timeout 2.2s, trả HTTP `200` (`ok`) hoặc `503` (`degraded`).
  - `UsersModule` (`GET /users/me`), `PlayersModule` (`GET /players/me`), `GameConfigModule` (`GET /config/default`, `GET /config/recruitment`).
  - `AdminModule`: `/admin/auth/*`, `GET /admin/me`, `GET /admin/dashboard` (kiểm tra quyền `dashboard:read`, ghi `AuditLog`).
- [`src/realtime.ts`](../apps/game-server/src/realtime.ts): `BattleGateway` trên Socket.IO namespace `/battle` (`OriginAdapter` giới hạn buffer 8KB), xác thực JWT người chơi lúc bắt tay và mỗi sự kiện `heartbeat` (rate limit 1 giây/lần).
- [`src/database.ts`](../apps/game-server/src/database.ts), [`src/redis.ts`](../apps/game-server/src/redis.ts), [`src/http.ts`](../apps/game-server/src/http.ts): Wrapper `PrismaClient`, `ioredis` với key theo namespace, và `HttpErrors` chuẩn hóa JSON lỗi.

---

## 4. Trang Quản trị, Worker & Cơ sở dữ liệu

### `apps/admin-panel`
- [`src/main.tsx`](../apps/admin-panel/src/main.tsx): Ứng dụng React 19 độc lập (cổng `5174`), đăng nhập bằng `/admin/auth/*`, tự làm mới token khi 401, kiểm tra quyền `dashboard:read` và hiển thị 4 thẻ giám sát (*Application*, *PostgreSQL*, *Redis*, *Environment/Config*). Các mục menu bên trái (`World`, `Balance`, `Operations`) hiện gắn nhãn `Unavailable` chờ phase sau.

### `apps/worker`
- [`src/main.ts`](../apps/worker/src/main.ts): Tiến trình nền tối giản kết nối Redis (`REDIS_URL`), theo dõi trạng thái `ready` / `unavailable` và ngắt kết nối sạch khi nhận `SIGINT`/`SIGTERM` — đóng vai trò nền tảng cho các job bất đồng bộ tương lai.

### `database/` & `scripts/`
- [`database/schema.prisma`](../database/schema.prisma): Mô hình hóa 12 bảng PostgreSQL (`User`, `Account`, `PlayerProfile`, `GameServer`, `RefreshToken`, `AdminUser`, `AdminRole`, `AdminPermission`, `AuditLog`, `GameConfigVersion`, `BayAttempt`, `AfkClaim`).
- Migrations SQL:
  - [`20261130000000_phase0`](../database/migrations/20261130000000_phase0/migration.sql): Bảng nền tảng + ràng buộc `RefreshToken_actor_kind_check` bắt buộc mỗi token chỉ thuộc về `User` hoặc `AdminUser`.
  - [`20261130000100_blackwater`](../database/migrations/20261130000100_blackwater/migration.sql): Thêm `bayClears` (`0..15`), `gold`, `experience`, `diamonds` vào `Account`, tạo `BayAttempt` và partial unique index `BayAttempt_first_clear` đảm bảo mỗi ải chỉ thưởng kim cương lần đầu một lần.
  - [`20261130000200_afk_chest`](../database/migrations/20261130000200_afk_chest/migration.sql): Tạo bảng `AfkClaim` với khóa chính `(accountId, periodStart)` và ràng buộc `claimedAt > periodStart`, remainder trong `[0..59999]`.
- [`database/seeds/development.ts`](../database/seeds/development.ts): Tạo server `development`, lưu snapshot `defaultConfig` và (nếu có biến môi trường `SEED_ADMIN_*`) tạo admin có quyền `dashboard:read`.
- [`scripts/prepare-prisma.mjs`](../scripts/prepare-prisma.mjs) & [`scripts/migrate-test.mjs`](../scripts/migrate-test.mjs): Kiểm tra tránh chạy lại `prisma generate` khi không đổi schema và áp migration vào schema kiểm thử `*_test`.

---

## 5. Bộ kiểm thử tự động (`tests/` & `apps/game-server/src/*.test.ts`)

| File test | Công cụ | Nội dung kiểm chứng |
| --- | --- | --- |
| [`tests/unit/shared.test.ts`](../tests/unit/shared.test.ts) | Vitest | Tỷ lệ banner luôn cộng đủ `10.000` sau khi lọc `jobCaps`, validation chặn ID trùng/sai tham chiếu, quy tắc chuyển scene, chuyển tọa độ đẳng cự hai chiều, đồng bộ khóa song ngữ `vi`/`en`. |
| [`tests/unit/bay.test.ts`](../tests/unit/bay.test.ts) | Vitest | Toàn bộ 15 ải thắng được ở chế độ Auto, 6 tướng vượt ải 1–5 bằng đánh thường, Kael giữ nộ ngắt *Quét neo* giúp giảm số lần quét và bảo toàn máu đội, từ chối dùng chiêu khi thiếu nộ hoặc đã thua. |
| [`apps/game-server/src/config.test.ts`](../apps/game-server/src/config.test.ts) | Jest | Kiểm tra bắt buộc `JWT_SECRET`, `GAME_ORIGINS`, chuẩn hóa email và chặn field thừa ở schema `registration`. |
| [`apps/game-server/src/afk-rewards.test.ts`](../apps/game-server/src/afk-rewards.test.ts) | Jest | Kiểm tra phần dư lẻ `goldRemainder`/`experienceRemainder` qua nhiều lần nhận liên tiếp và trường hợp đồng hồ lùi. |
| [`apps/game-server/src/api.integration.test.ts`](../apps/game-server/src/api.integration.test.ts) | Jest + Supertest | Chạy trên PostgreSQL & Redis thật: kiểm tra health, đăng ký/đăng nhập/xoay refresh token đồng thời, toàn bộ 15 ải Vịnh Triều Đen + chống gửi đúp/đua lệnh nhận kim cương lần đầu, tích lũy AFK nhiều chặng + nhận đồng thời từ 2 phiên, phân quyền admin + audit log, và WebSocket `/battle` heartbeat. |
| [`tests/browser/client.spec.ts`](../tests/browser/client.spec.ts) | Playwright | E2E đăng ký tài khoản, điều hướng toàn bộ Hub trên desktop & mobile (390px), mở Sân 2.5D, tải lại giữ phiên, đăng xuất, và kiểm tra Admin Panel độc lập. |
| [`tests/browser/bay.spec.ts`](../tests/browser/bay.spec.ts) | Playwright | E2E khách chơi thử 5 ải Vịnh Triều Đen, đổi vị trí đội hình, chọn mục tiêu, dùng Kael ngắt Quét neo trên màn hình mobile 390×800 và lưu tiến độ khi tải lại. |
| [`tests/browser/bay-account.spec.ts`](../tests/browser/bay-account.spec.ts) | Playwright | E2E tài khoản thật với 2 trình duyệt: giả lập rớt mạng lúc `finish` ải 1-1 để kiểm tra tự gửi bù biên nhận khi reload, và 2 tab cùng bấm nhận Rương AFK đảm bảo nhận thưởng một lần duy nhất. |
