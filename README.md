# Hắc Ấn Mê Cung

[Hắc Ấn Mê Cung · Hướng dẫn toàn bộ game và Thành Trì Mạo Hiểm Giả](HAC_AN_ME_CUNG.md)


Bản Godot là RPG hầm ngục thời trung cổ. Tập hợp đội tại Đại Sảnh Tro, xuống Hầm Tro Tàn và phá phong ấn của Vua Rỗng. Sổ khắc ấn trong Hồ sơ ghi lại lịch sử thành Khâm Thạch và nguồn gốc sức mạnh của người chơi.

Workspace hiện chứa **hai phiên bản song song** của trò chơi:

1. **Bản Prototype Godot 4.7** (nằm ở thư mục gốc, chạy qua `project.godot` và thư mục `game/`): bản chơi thử viết bằng GDScript, lưu hồ sơ cục bộ và kết nối máy chủ khi chiêu mộ, mô phỏng trọn vẹn vòng lặp tạo nhân vật, chiến đấu tự động, chuyển chức 42 nghề, chiêu mộ đồng đội, trang bị và tích lũy thưởng offline 8 giờ.
2. **Bản Web Full-Stack Monorepo** (nằm trong `AFK-ANIME-RPG/`, được đánh dấu `.gdignore` để Godot bỏ qua): bản game web dùng Phaser 3 + TypeScript + NestJS + PostgreSQL + Redis, triển khai tài khoản người chơi, chiến dịch **Vịnh Triều Đen** (15 ải cho tài khoản / 5 ải chơi thử cho khách) có xác thực replay phía máy chủ, **Rương AFK** 8 giờ, **Main Hub** 9 khu vực, **Admin Panel**, và **Worker**.

---

## Mục lục các file chú thích

| Tài liệu | Phạm vi giải thích |
| --- | --- |
| [game/README.md](game/README.md) | Chi tiết toàn bộ bản **Godot Prototype**: scene `main.tscn`, 5 script GDScript (`main.gd`, `battle.gd`, `jobs.gd`, `progress.gd`, `hero_art.gd`), công thức chiến đấu, chuyển chức, lưu file an toàn và plugin MCP. |
| [art/README.md](art/README.md) | Chi tiết bộ tài nguyên hình ảnh nhân vật Kiếm sĩ (`swordsman-male.png`, `swordsman-female.png`), bản vẽ concept/chibi và prompt thiết kế gốc. |
| [AFK-ANIME-RPG/docs/GAME_SYSTEMS_EXPLAINED.md](AFK-ANIME-RPG/docs/GAME_SYSTEMS_EXPLAINED.md) | Giải thích **toàn bộ chức năng gameplay** của bản Web: luồng khách/tài khoản, chiến đấu Vịnh Triều Đen, cơ chế ngắt chiêu boss *Quét neo*, Rương AFK lũy tiến, Main Hub 9 màn hình và phân tách phần chạy thật vs phần xem trước mẫu. |
| [AFK-ANIME-RPG/docs/CODEBASE_ANNOTATIONS.md](AFK-ANIME-RPG/docs/CODEBASE_ANNOTATIONS.md) | Chú thích **từng file mã nguồn** trong `AFK-ANIME-RPG`: `packages/*`, `apps/game-client`, `apps/game-server`, `apps/admin-panel`, `apps/worker`, `database/`, `scripts/` và bộ kiểm thử `tests/`. |

Ngoài các file chú thích mới kể trên, thư mục [AFK-ANIME-RPG/docs/](AFK-ANIME-RPG/docs/) còn lưu các tài liệu thiết kế và đặc tả gốc (`GDD.md`, `ARCHITECTURE.md`, `API_SPEC.md`, `DATABASE.md`, `CONFIG_SYSTEM.md`, `TECHNICAL_SPEC.md`, `DEVELOPMENT_GUIDE.md`, `PHASE_0_REPORT.md`).

---

## Cấu trúc tổng thể của workspace

```text
new-game-project/
├── project.godot                     # Cấu hình Godot 4.7 ("Tinh Hải Ký", scene chính res://game/main.tscn)
├── node_2d.tscn                      # Scene Node2D trống mặc định (chưa dùng trong luồng chính)
├── icon.svg                          # Icon mặc định của project Godot
├── .mcp.json                         # Cấu hình kết nối Godot MCP Toolkit cho trợ lý AI
├── game/                             # Mã nguồn gameplay của bản Prototype Godot
│   ├── main.tscn                     # Scene gốc (Control "TinhHaiKy") gắn main.gd
│   ├── main.gd                       # Màn tạo nhân vật, giao diện sảnh, vòng lặp trận và tự cày ải
│   ├── battle.gd                     # Mô phỏng chiến đấu thời gian thực và vẽ đấu trường 2D
│   ├── jobs.gd                       # Dữ liệu 6 nghề gốc, cây 42 nghề (4 bậc), 6 đồng đội mẫu
│   ├── progress.gd                   # Lưu/nạp tiến độ (.save/.tmp/.bak), AFK offline 8h, trang bị, nâng cấp
│   └── hero_art.gd                   # Nạp sprite khởi đầu cho nghề Swordsman (Nam/Nữ)
├── art/characters/                   # Sprite Swordsman & bản phác thảo concept/chibi + prompt
├── addons/godot_mcp_toolkit/         # Plugin Godot MCP Toolkit (cầu nối điều khiển editor/runtime qua MCP)
└── AFK-ANIME-RPG/                    # Monorepo bản Web (Phaser + NestJS + React Admin + Prisma + Redis)
    ├── apps/game-client/             # Game web Phaser 3 + DOM Hub + Chiến dịch Vịnh Triều Đen
    ├── apps/game-server/             # API REST v1 + Socket.IO (/battle) + xác thực trận & Rương AFK
    ├── apps/admin-panel/             # Bảng điều khiển quản trị React 19
    ├── apps/worker/                  # Tiến trình nền kết nối Redis
    ├── packages/                     # 5 package dùng chung (types, validation, utils/combat, config, constants)
    ├── database/                     # Prisma schema, 3 SQL migrations và script seed phát triển
    ├── docs/                         # Tài liệu thiết kế, API, kiến trúc và file chú thích chi tiết
    └── tests/                        # Kiểm thử đơn vị (Vitest) và E2E trình duyệt (Playwright)
```

---

## Đối chiếu chức năng giữa bản Godot Prototype và bản Web

| Chức năng | Prototype Godot (`game/`) | Bản Web (`AFK-ANIME-RPG/`) |
| --- | --- | --- |
| **Tạo nhân vật chính** | Có: nhập tên (tối đa 20 ký tự), chọn Nam/Nữ và 1 trong 6 nghề Job 1. | Chưa mở màn tạo nhân vật: dùng tài khoản email/mật khẩu; Hub hiển thị nhân vật mẫu **Hải Lam** (Kiếm sư), hoặc chơi thử nhanh ở chế độ khách (`?play=bay`). |
| **Đội hình & Vị trí** | Tối đa 6 tướng (1 chính + tối đa 5 đồng đội), 3 tuyến × 2 vị trí, kéo thả hoặc chạm để xếp, lưu 3 đội hình. | Cố định 6 tướng (`Hải Lam`, `Kael`, `Sable`, `Orin`, `Nera`, `Lyra`) ở Vịnh Triều Đen; cho phép hoán đổi tự do 6 ô (Trước/Giữa/Sau × Trên/Dưới) trước trận. |
| **Chiến đấu & Điều khiển** | Tự đánh theo tốc độ `×1 / ×2 / ×3`, bật/tắt `Auto Skill`, nút `Thi triển kỹ năng` chung khi có tướng đủ 100 năng lượng. Thua ở ải cao tự lùi về quét `best_stage` 1 trận rồi thử lại. | Mô phỏng cố định `STEP = 1/30`s dùng chung Client & Server; tốc độ `×1 / ×2 / ×3`, `Tự dùng tuyệt kỹ`, **chạm mục tiêu địch** để tập trung hỏa lực, **chạm từng nút tướng** đủ 100 nộ để tung tuyệt kỹ; có cơ chế **boss báo đòn Quét neo (2s) và ngắt chiêu bằng Phá Thế**. |
| **Chuyển chức (Job Tree)** | Có đầy đủ 42 nghề (6 Job 1 × 2 nhánh × 3 bậc tại cấp 5, 12, 20), mở khóa kỹ năng và thưởng chỉ số theo bậc. | Có dữ liệu 6 Job 1 trong `default.json` và giới hạn hạng theo Job (`1:D, 2:B, 3:S, 4:SSS`) trong `recruitment.json`; cây chuyển chức in-game chưa mở. |
| **Công Hội** | Chiêu mộ ×1/×10 bằng Lệnh, lịch sử theo hồ sơ, mảnh riêng cho từng đồng đội và 15 cấp Sao – Trăng – Mặt Trời. Máy chủ quyết định kết quả và lưu bộ đếm bảo đảm. | Thương Hội có giao diện xem trước tỷ lệ. |
| **Trang bị & Nâng cấp** | Có: 4 món trang bị (`Hộ phù san hô`, `Nhẫn tinh thạch`, `Tinh bàn bạc`, `Bùa hải đăng`) tăng máu và công cho người đeo. Đồng đội tăng cấp bằng EXP và vàng. | Trang bị và túi đồ chi tiết đang là dữ liệu hiển thị mẫu trong `inventory` (`Tinh thạch`); vàng, EXP và kim cương tài khoản được lưu thật trên PostgreSQL. |
| **Thưởng AFK offline** | Có: tối đa 8 giờ (tính nếu rời game ≥ 60 giây), thưởng EXP/vàng/nguyên liệu theo `best_stage` + cơ hội rơi trang bị nếu ≥ 10 phút. | Có (chạy thật với máy chủ sau khi thắng ải 1-1): tích lũy tối đa 8 giờ, tính chính xác theo **từng chặng thời gian vượt ải**, giữ phần dư lẻ trong `AfkClaim`, nhận 1 lần cho mỗi kỳ. |
| **Lưu trữ & Bảo mật** | Lưu cục bộ bằng `ConfigFile` tại `user://tinh_hai_ky.save` (xoay file `.tmp` / `.bak`). | Lưu trên PostgreSQL qua NestJS + Prisma; server chạy lại toàn bộ lệnh trận để chống gian lận kết quả/tốc độ; bản khách lưu `localStorage`. |
| **Đa ngôn ngữ & Giao diện phụ** | Chỉ có tiếng Việt; sảnh nối Chiến đấu, Chuyển chức, Đồng đội, Đội hình, Trang bị và Công Hội. | Song ngữ `vi` / `en`; Main Hub 9 khu vực (`Bến Viễn Chinh`, `Bản Đồ Phiêu Lưu`, `Tháp Bóng Tối`, `Thương Hội`, `Tướng`, `Túi đồ`, `Đội hình`, `Nhiệm vụ`, `Thêm`) + sân thử nghiệm 2.5D đẳng cự. |

[Bản mở rộng 126 đồng đội, sổ tay và phòng thử](game/CHARACTER_EXPANSION.md)
