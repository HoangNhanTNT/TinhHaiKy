# Chú thích Prototype Godot 4.7 — Hắc Ấn Mê Cung

Thư mục `game/` chứa **bản prototype chơi được hoàn toàn offline** của game **Hắc Ấn Mê Cung**, được xây dựng bằng Godot 4.7 (GL Compatibility) và lập trình giao diện thuần bằng mã GDScript.

Từ **Đại Sảnh Tro**, chọn **Vào hầm** để tiếp tục chiến dịch hoặc **Bản đồ → Di tích** để thách đấu trong Lăng Vua Rỗng. **Sổ khắc ấn** ghi lại nguồn gốc phong ấn, các thế lực và sáu nghề khởi đầu. Trên máy tính, game tiếp tục dùng hồ sơ Tinh Hải Ký khi tìm thấy tiến độ cũ.

---

## 1. Cấu hình Project & Các file ngoài `game/`

| File | Vai trò |
| --- | --- |
| [`../project.godot`](../project.godot) | Khai báo tên game `"Hắc Ấn Mê Cung"`, scene khởi động `res://game/main.tscn`, độ phân giải `1180×740` (`stretch/mode="canvas_items"`, `aspect="expand"`), renderer `gl_compatibility`, vật lý `Jolt Physics`, và bật plugin `godot_mcp_toolkit` kèm autoload `MCPRuntimeServer`. |
| [`main.tscn`](main.tscn) | Scene chính chỉ gồm duy nhất một node gốc `Control` tên `TinhHaiKy` (`anchors_preset = 15`, full rect) gắn script [`main.gd`](main.gd). Toàn bộ UI con được sinh động bằng code trong `main.gd`. |
| [`../node_2d.tscn`](../node_2d.tscn) | Scene `Node2D` trống mặc định khi tạo project, không nằm trong luồng chạy chính. |
| [`../.mcp.json`](../.mcp.json) & `../addons/godot_mcp_toolkit/` | Cầu nối MCP (`@npgamedev/godot-mcp-server`) phục vụ điều khiển Godot Editor từ trợ lý AI, không chứa logic gameplay. |

---

## 2. Chú thích chi tiết từng script trong `game/`

### [`jobs.gd`](jobs.gd) — Định nghĩa 6 nghề khởi đầu, cây 42 nghề & đồng đội

Kế thừa `RefCounted`, đóng vai trò từ điển dữ liệu tĩnh cho nhân vật:

- **`JOBS` (6 nghề Job 1)**:
  | Nghề | Vai trò | Màu | HP | ATK | Tầm đánh (`reach`) | Nhịp đánh (`pace`) | Tốc độ (`speed`) | Kỹ năng gốc |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | `Swordsman` | Tiên phong | `#e99c6e` | 170 | 21 | 42 | 1.02s | 108 | `Trảm kích` |
  | `Fighter` | Đấu sĩ | `#ef7582` | 151 | 25 | 39 | 0.94s | 121 | `Chấn kích` |
  | `Mage` | Sát thương phép | `#bd9aff` | 97 | 26 | 173 | 1.23s | 83 | `Tinh hỏa` |
  | `Priest` | Hồi phục | `#7de6bc` | 112 | 15 | 162 | 1.12s | 85 | `Hồi quang` |
  | `Archer` | Tầm xa | `#e9ce74` | 106 | 22 | 197 | 0.90s | 95 | `Liên xạ` |
  | `Rogue` | Đột kích | `#77c2ed` | 115 | 23 | 37 | 0.76s | 146 | `Ảnh kích` |
- **Cây chuyển chức 4 bậc (`paths` & `techniques`)**:
  - Mỗi Job 1 rẽ **2 nhánh (`branch` = 0 hoặc 1)**, mỗi nhánh đi qua 3 bậc nâng cấp (`tier` 2, 3, 4) mở khóa ở các mốc cấp **`PROMOTION_LEVELS = [5, 12, 20]`** — tổng cộng `6 × (1 + 2 × 3) = 42` chức danh nghề:
    - `Swordsman`: Nhánh 1 (`Swordmaster` → `Blade Master` → `Sword Saint` | `Kiếm khí`, `Song trảm`, `Thiên kiếm`) · Nhánh 2 (`Knight` → `Crusader` → `Paladin` | `Hộ thuẫn`, `Thánh giáp`, `Bất khuất`).
    - `Fighter`: Nhánh 1 (`Berserker` → `Warlord` → `Warbringer` | `Cuồng chiến`, `Nộ kích`, `Chiến thần`) · Nhánh 2 (`Dragoon` → `Dragon Knight` → `Dragon Lord` | `Long kích`, `Long hỏa`, `Long uy`).
    - `Mage`: Nhánh 1 (`Elementalist` → `Elemental Master` → `Arch Elementalist` | `Bão nguyên tố`, `Hỏa triều`, `Thiên thạch`) · Nhánh 2 (`Sorcerer` → `Warlock` → `Void Arcanist` | `Hư ấn`, `Hút sinh lực`, `Vực hư không`).
    - `Priest`: Nhánh 1 (`Cleric` → `High Priest` → `Archbishop` | `Phúc lành`, `Tịnh hóa`, `Thánh quang`) · Nhánh 2 (`Oracle` → `Prophet` → `Seraph` | `Tiên tri`, `Thiên hộ`, `Ân sủng`).
    - `Archer`: Nhánh 1 (`Sniper` → `Sharpshooter` → `Deadeye` | `Xuyên giáp`, `Ưng nhãn`, `Độc tiễn`) · Nhánh 2 (`Ranger` → `Beastmaster` → `Wildwarden` | `Tên săn`, `Bầy sói`, `Mưa tên`).
    - `Rogue`: Nhánh 1 (`Assassin` → `Shadowblade` → `Nightblade` | `Ám sát`, `Ảnh vũ`, `Dạ sát`) · Nhánh 2 (`Thief` → `Phantom Thief` → `Treasure Hunter` | `Đoạt thế`, `Tàn ảnh`, `Kho báu`).
- **`COMPANIONS` (danh sách đồng đội của hồ sơ đời đầu)**:
  1. `Lyra` (`Priest`, Nữ) và `Kael` (`Fighter`, Nam) — được cấp sẵn lúc tạo tài khoản (`START_RECRUITS = 2`).
  2. `Nera` (`Archer`, Nữ), `Orin` (`Mage`, Nam), `Sable` (`Rogue`, Nữ), `Torren` (`Swordsman`, Nam) — giữ nguyên tên và nghề khi mở hồ sơ cũ.
- **Hàm tiện ích**: `title(hero)` trả về tên nghề theo bậc & nhánh hiện tại; `skill(hero)` trả về tên tuyệt kỹ tương ứng; `create_hero(...)` khởi tạo dictionary tướng cấp 1, bậc 1, `branch = -1`.

---

### [`hero_art.gd`](hero_art.gd) — Nạp sprite chân dung, spritesheet 6 tư thế, icon skill & VFX

- Preload ảnh chân dung khởi đầu (`swordsman-male.png`, `swordsman-female.png`), **11 spritesheet 6 frame (`1536×256`)** cho cả 6 nghề chơi được lẫn 4 loại quái/boss (`raider`, `gunner`, `diver`, `warden`), **14 icon kỹ năng (`128×128`)** và **8 spritesheet VFX 4 frame (`1024×256`)**.
- `sheet_texture(job, gender)` / `enemy_sheet(kind)`: trả về spritesheet hành động cho từng nhân vật và quái (`melee`, `ranged`, `diver`, `boss`).
- `starter_texture(job, gender)`: trả về ảnh gốc cho `Swordsman`, và `AtlasTexture` frame 0 (`256×256`) từ spritesheet cho 5 nghề còn lại (`Fighter`, `Mage`, `Priest`, `Archer`, `Rogue`) để hiển thị đầy đủ chân dung ở màn tạo nhân vật, sidebar và tab Đội hình.
- `skill_icon(job, ultimate)` & `vfx_sheet(job, heal, enemy_kind)`: trả về icon kỹ năng và hiệu ứng VFX tương ứng.

---

### [`progress.gd`](progress.gd) — Lưu trữ, kinh tế, nâng cấp & phần thưởng AFK

Quản lý toàn bộ trạng thái hồ sơ người chơi (`data: Dictionary`) và ghi đĩa an toàn:

- **Định dạng & an toàn file lưu (`SAVE = "user://tinh_hai_ky.save"`)**:
  - `save_profile()` cập nhật `last_seen = now()`, ghi ra `tinh_hai_ky.save.tmp`, xoay bản cũ thành `.bak` rồi đổi `.tmp` thành `.save` (tránh hỏng file nếu tắt đột ngột).
  - `load_profile()` thử đọc tuần tự `[.save, .save.tmp, .save.bak]`.
- **Khởi tạo hồ sơ (`create_profile`)**:
  - Nhân vật chính ở `stage = 1`, `best_stage = 0`, `gold = 60`, `xp = 0`, `materials = 0`, `gear = []`, `auto_skill = true`, `speed = 1`.
  - Mở sẵn 2 đồng đội đầu tiên (`Lyra`, `Kael`) và đưa cả hai vào các vị trí phù hợp của đội hình thứ nhất.
- **Hằng số & danh sách trang bị**:
  - Ba tuyến với hai ô mỗi tuyến trong `data/party/progression.json`. Đội hình luôn có nhân vật chính.
  - Giá đổi vàng sang Lệnh Chiêu Mộ nằm trong `data/guild/companions.json`.
  - `GEAR = ["Hộ phù san hô", "Nhẫn tinh thạch", "Tinh bàn bạc", "Bùa hải đăng"]`.
- **Tiến độ ải & Lên cấp**:
  - `xp_goal() = 45 + 12 * (level - 1)`. Hàm `grant()` tự động cộng dồn EXP và tăng `hero["level"]` khi đủ mốc.
  - `clear_stage()` (vượt ải mới lần đầu):
    - `xp = 42 + 8 * stage`, `gold = 28 + 4 * stage`, `materials = 4 + stage`.
    - Cứ mỗi 3 ải (`stage % 3 == 0`) nhận chắc chắn 1 món trang bị xoay vòng trong `GEAR`.
    - Cập nhật `best_stage` và tăng `stage += 1`.
  - `farm_stage(stage)` (quét lại ải cũ):
    - `xp = 18 + 4 * stage`, `gold = 14 + 2 * stage`, `materials = 2 + stage / 2` (chia nguyên), không rơi trang bị.
- **Thưởng AFK offline (`claim_offline`)**:
  - Giới hạn tích lũy tối đa **`AFK_CAP = 8 * 3600`** giây (8 giờ). Bỏ qua nếu thời gian vắng mặt `< 60` giây.
  - Công thức theo phút `minutes = elapsed / 60.0` và `cleared = best_stage`:
    - `xp = floori(minutes * (2.0 + cleared * 0.45))`
    - `gold = floori(minutes * (3.0 + cleared * 0.65))`
    - `materials = floori(minutes * (1.0 + cleared * 0.12))`
  - Nếu offline `>= 10` phút: có xác suất `minf(0.8, minutes / 360.0)` nhận thêm 1 trang bị ngẫu nhiên. Nếu lưu file lỗi sẽ rollback toàn bộ `data`.
- **Quản lý đội hình & Chuyển chức**:
  - `profile.guild` quản lý Lệnh, mảnh, đồng đội trùng và lịch sử. Đồng đội mới chờ ở danh sách dự bị.
  - `crew.train()` nâng 1, 5, 10 hoặc số cấp mua được. EXP đã có giảm chi phí.
  - `formations.save()` lưu các vị trí theo ID và có thể chọn đội hình ra trận.
  - `promote(branch)`: yêu cầu `tier < 4` và cấp độ đạt `PROMOTION_LEVELS[tier - 1]` (`5`, `12`, `20`). Nhánh (`0` hoặc `1`) được chốt vĩnh viễn khi chuyển chức từ bậc 1 lên bậc 2.

---

### [`battle.gd`](battle.gd) — Mô phỏng chiến đấu & Đồ họa đấu trường 2D

Kế thừa `Control`, phát tín hiệu `resolved(victory: bool)` khi kết thúc trận:

- **Sân đấu & Bố trí đội hình (`begin`, `_spawn_position`)**:
  - Khung tọa độ chuẩn `FIELD = Vector2(720, 326)`, co giãn theo kích thước node trong `_draw()`.
  - Đội ta đứng bên trái trên 3 tuyến `LINE_X = [192.0, 140.0, 84.0]`, mỗi tuyến tối đa 2 ô (`y = 119.0` và `212.0`):
    - Tầm xa (`reach > 100`: Mage, Priest, Archer) ưu tiên hàng sau `[2, 1, 0]`.
    - `Rogue` ưu tiên hàng giữa `[1, 0, 2]`.
    - Các nghề cận chiến (`Swordsman`, `Fighter`) ưu tiên hàng trước `[0, 1, 2]`.
  - **Quy đổi chỉ số tướng**:
    - `rank = 1.0 + 0.105 * (level - 1) + 0.24 * (tier - 1)` (+ `0.22` khi đeo phụ kiện và `0.08` mỗi bước tiến hóa cao hơn mức ban đầu).
    - `hp = spec.hp * rank`, `atk = spec.atk * rank`.
    - Tướng bậc 3 khởi đầu với `25` năng lượng, bậc 4 khởi đầu với `50` năng lượng.
  - **Sinh quái địch**:
    - Số lượng `count = mini(5, 2 + ceili(stage / 4.0))`, hệ số `scale = 1.0 + 0.093 * (stage - 1)`.
    - Các ải chia hết cho 5 (`stage % 5 == 0`): con đầu tiên là Boss **`Hộ vệ vực sâu`** (HP `160 * scale`, ATK `21 * scale`, bậc 2).
    - Quái thường có `Pháp đồ` (tầm xa `reach = 151` ở vị trí `index % 3 == 2`) và `Hải thú` (cận chiến `reach = 37`), cùng HP `91 * scale`, ATK `13 * scale`, `pace = 1.30`, `speed = 88.0`.
- **Vòng lặp chiến đấu (`_process`, `_step`)**:
  - `dt = minf(delta, 0.05) * speed` (tốc độ ×1, ×2, ×3). Giới hạn thời gian trận là **75 giây mô phỏng** (`clock >= 75.0` bị xử thua).
  - Mỗi đơn vị còn sống tìm mục tiêu gần nhất (`_nearest`), tiến về phía mục tiêu nếu ngoài tầm đánh `reach`, ngược lại tung đòn thường mỗi `pace` giây:
    - Sát thương đòn thường: `atk * (1.0 + 0.06 * (tier - 1))`, cộng `+25` năng lượng (tối đa 100).
    - Khi tuyệt kỹ sẵn sàng, đồng minh tự thi triển nếu bật Tự động. Chạm một địch để ưu tiên mục tiêu cho di chuyển và đòn đánh trực tiếp. Chạm khoảng trống để bỏ chọn.
    - Ở Ngai Tro Lạnh và ải 1-5 Hầm Tro Tàn, boss báo trước đòn đánh toàn đội trong 3 giây chiến đấu. Trong khoảng này, đội giữ tuyệt kỹ kể cả khi bật Tự động. Bấm **Ngắt chiêu** khi có ít nhất một đồng minh sẵn sàng.
- **Hiệu ứng kỹ năng theo nghề & nhánh (`_cast`)**:
  - Sức mạnh cơ sở `force = atk * (1.85 + 0.38 * (tier - 1))` (nhân thêm `1.25` nếu `branch == 0` với `Swordsman`, `Fighter`, `Archer`, `Rogue`).
  - `Priest`: hồi máu đồng minh có tỷ lệ máu thấp nhất (`1.35 * force`); nhánh 0 tạo thêm khiên (`0.55 * force`, tối đa 35% máu); nhánh 1 hoặc từ bậc 3 trở lên hồi thêm cho toàn đội (`0.38 * force`).
  - `Rogue`: chọn kẻ địch ít máu nhất để áp sát (`target.pos + (-29, 0)`) trước khi gây sát thương.
  - `Mage` hoặc nhánh 1 của `Fighter` / `Archer`: đánh lan toàn bộ kẻ địch còn lại (`0.67 * force` cho Mage nhánh 0, `0.42 * force` cho các trường hợp lan khác).
  - Nhánh 1 của `Swordsman` / `Rogue`: tự tạo khiên bảo vệ bản thân (`0.72 * force`, tối đa 45% máu).
  - Từ bậc 3 trở lên, hoặc `Mage` nhánh 1: tự hồi phục sinh lực (`0.19 * force`, hoặc `0.32 * force` ở bậc 4).
- **Vẽ đồ họa, Hoạt cảnh & VFX (`_draw`, `_draw_actor`, `_draw_cutin`, `_spawn_vfx`)**:
  - Vẽ nền lưới chéo không gian, 45 đốm sao, vòng tròn đấu trường ở giữa, sắp xếp theo trục Y để tạo chiều sâu.
  - Vẽ từng tướng và quái bằng `draw_texture_rect_region()` từ spritesheet `6×1` (`idle` nhịp thở, `move` chạy nảy bước, `attack` chém/bắn, `ultimate` tung tuyệt kỹ, `hit` giật lùi + chớp sáng, kèm lao tới `lunge_x`).
  - Vẽ VFX 4 frame (`vfx-slash-teal`, `vfx-impact-gold`, `vfx-heal-aqua`, `vfx-arrow-gale`, `vfx-starfall`, `vfx-shadow-cross`, `vfx-cutlass-red`, `vfx-anchor-sweep`) bay theo đạn đạo (Archer/Mage/Pháp đồ) hoặc bùng nổ tại mục tiêu, kèm thanh máu, thanh năng lượng vàng và banner **Cut-In tuyệt kỹ** không chặn thao tác ở góc trên trái đấu trường.

---

### [`main.gd`](main.gd) — Giao diện người chơi & điều phối vòng lặp game

- **Khởi động (`_ready`)**:
  - Áp dụng theme tối màu hải cảng (`_theme`).
  - Nếu nạp được file lưu (`profile.load_profile()`): nhận thưởng offline (`claim_offline()`), mở giao diện chính và hiện popup `AcceptDialog` *Phần thưởng AFK* nếu vắng mặt từ 1 phút trở lên.
  - Nếu chưa có file lưu: mở màn hình **Tạo nhân vật** (`_build_creator()`).
- **Màn hình Tạo nhân vật (`_build_creator`)**:
  - Nhập tên (tối đa 20 ký tự), chọn giới tính (`Nam`/`Nữ`), chọn 1 trong 6 nghề khởi đầu và xem trước sprite (nếu là Swordsman) + 2 nhánh tiến cấp.
- **Màn hình Game chính (`_build_game`)** có các lối vào sau:
  1. **`Chiến đấu` (`_build_battle`)**: Khung đấu trường `Battle`, nút đổi tốc độ (`×1 / ×2 / ×3`), bật/tắt `Auto Skill`, nút `Thi triển kỹ năng` (bật khi có tướng sẵn sàng ở chế độ thủ công hoặc khi boss đang vận chiêu), cùng cột bên phải hiển thị thông tin nhân vật chính & trạng thái có thể chuyển chức.
  2. **Đồng đội và Đội hình** mở danh sách sở hữu, hồ sơ chi tiết và bàn xếp đội.
  3. **`Chuyển chức` (`_build_jobs`)**: Hiển thị cây 2 nhánh × 3 bậc của nhân vật chính và nút chuyển chức khi đủ cấp `[5, 12, 20]`.
  4. **Trang bị** mở ô phụ kiện của nhân vật chính. Mỗi đồng đội có cùng chức năng trong hồ sơ riêng.
- **Vòng lặp tự động cày ải (`_battle_result`, `_begin_round`)**:
  - Thắng ải mới: nhận thưởng, chờ `2.2s` rồi tự vào ải kế tiếp.
  - Thua ải mới khi đã từng qua ít nhất 1 ải (`best_stage > 0`): tự chuyển sang trạng thái `farming = true` sau `4.0s`, đánh lại `best_stage` một trận để kiếm thêm tài nguyên rồi quay lại thử thách ải hiện tại sau `2.2s`. Nếu thua ngay ải 1 (`best_stage == 0`), thử lại sau `4.0s`.
- **Tự động lưu**: lưu định kỳ mỗi `12.0` giây trong `_process()` và ngay khi người chơi đóng cửa sổ (`NOTIFICATION_WM_CLOSE_REQUEST`).

## Công Hội và tiến hóa đồng đội

[Báo cáo hệ thống đồng đội, đội hình và chiêu mộ theo nghề](CREW_AND_RECRUITMENT.md) liệt kê cấu hình cân bằng, thay đổi dữ liệu và kiểm thử.

Từ sảnh, chọn **Công Hội** để xem hồ sơ đồng đội, tỷ lệ theo nghề hoặc mở 1/10 thẻ. Trong **Đội hình**, nút **Nâng sao** mở chi tiết đồng đội. Một hồ sơ nhận 10 Lệnh khi dùng hệ thống lần đầu. Có thể đổi thêm Lệnh với giá 90 vàng. Mỗi cấp tiến hóa sau cấp ban đầu cộng thêm 8% máu và công cơ bản của nghề.

| Tệp | Vai trò |
| --- | --- |
| `scenes/guild/Guild.tscn`, `game/guild/guild_ui.gd`, `game/guild/widgets.gd` | Sảnh, thẻ, tỷ lệ, lịch sử, kết quả và nâng sao |
| `art/arenas/meridian-guild.webp` | Hình nền Công Hội dùng chung với bản web |
| `data/guild/companions.json`, `game/guild/catalog.gd` | Chín đồng đội, chân dung, phẩm chất, chi phí và chỉ số tiến hóa |
| `game/guild/recruitment.gd`, `game/guild/gateway.gd` | Ghi lượt chờ, nhận kết quả, thêm đồng đội hoặc mảnh, lưu và thử lại |
| `game/main.gd`, `game/progress.gd`, `game/battle.gd`, `scripts/vfx/director.gd` | Lối vào từ sảnh và đội hình, túi đồ, lưu cũ, chỉ số chiến đấu và âm thanh tiến hóa |
| `AFK-ANIME-RPG/apps/game-server/src/native-guild.ts`, `app.ts` cùng thư mục | API tỷ lệ và quay thưởng dùng cấu hình banner standard của dự án |
| `AFK-ANIME-RPG/database/schema.prisma`, hai migration `202611300001_native_guild_roll` và `202611300002_native_guild_pity` | Biên nhận mỗi lượt và tiến độ bảo đảm của hồ sơ |
| `tests/guild_recruitment.gd`, `AFK-ANIME-RPG/apps/game-server/src/api.integration.test.ts` | Kiểm tra kinh tế, lưu và mở lại, tăng chỉ số, kích thước giao diện, yêu cầu song song và bảo đảm |

Máy chủ game cần chạy cùng PostgreSQL với các migration của dự án. Godot kết nối đến `http://127.0.0.1:3000/api/v1` theo mặc định. Khi chạy trên điện thoại hay máy khác, đặt `guild/api_url` trong Project Settings hoặc biến môi trường `TINH_HAI_GUILD_API` thành địa chỉ máy chủ. Nếu triển khai máy chủ ngoài cây mã nguồn, đóng gói cả `data/guild/companions.json` và `data/skills/expedition.json` theo cấu trúc thư mục gốc. Có thể chỉ định từng đường dẫn bằng `NATIVE_GUILD_CATALOG` và `NATIVE_GUILD_SKILLS`.

Lệnh, đồng đội, bậc nghề, mảnh và lịch sử nằm trong hồ sơ Godot trên thiết bị. Máy chủ giữ kết quả và bộ đếm bảo đảm theo mã hồ sơ. Khi kết nối bị ngắt, Công Hội giữ mã lượt đang chờ để thử lại. Chạy thử xuyên suốt bằng `godot --headless --path . --script res://tests/guild_recruitment.gd -- --online` khi máy chủ đang hoạt động. Bộ thử dùng hồ sơ tạm riêng.

Xem [bản mở rộng 42 nghề, sổ tay, phòng thử và kết quả kiểm thử](CHARACTER_EXPANSION.md).
