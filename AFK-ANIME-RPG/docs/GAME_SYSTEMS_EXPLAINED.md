# Giải thích toàn bộ chức năng gameplay — Bản Web (`AFK-ANIME-RPG`)

Tài liệu này mô tả chi tiết **các chức năng đã thực sự được lập trình** trong bản web **Tinh Hải Ký** (`AFK-ANIME-RPG`), phân biệt rõ đâu là tính năng chạy thật kết nối máy chủ/database và đâu là giao diện xem trước (preview/sample data).

---

## 1. Tổng quan trạng thái triển khai các tính năng

| Hệ thống | Trạng thái hiện tại | Nơi lưu trạng thái |
| --- | --- | --- |
| **Đăng ký, Đăng nhập, Phiên làm việc** | **Chạy thật** | PostgreSQL (`User`, `Account`, `RefreshToken`) + Cookie HttpOnly + JWT trong bộ nhớ trang |
| **Chuyển ngữ (`vi` / `en`)** | **Chạy thật** | `localStorage['thk.locale']` |
| **Chiến dịch Vịnh Triều Đen (Tài khoản: 15 ải)** | **Chạy thật + Xác thực replay phía server** | PostgreSQL (`Account`, `BayAttempt`) + journal tạm trong `localStorage` |
| **Chơi thử Vịnh Triều Đen (Khách `?play=bay`: 5 ải)** | **Chạy thật (Offline trên trình duyệt)** | `localStorage['thk.blackwater.v1.guest.*']` |
| **Rương AFK (tối đa 8 giờ)** | **Chạy thật + Đồng bộ giao dịch** | PostgreSQL (`AfkClaim`, `Account`) + khóa chống trùng trong `sessionStorage` |
| **Bảng tỷ lệ Chiêu mộ & Hạng F–SSS** | **Lấy công thức/cấu hình thật từ API** | Máy chủ tính toán từ `recruitment.json`, nhưng chưa mở giao dịch quay tướng thật |
| **Khu thử nghiệm 2.5D đẳng cự** | **Chạy thật (Canvas Phaser)** | Vẽ lưới 6×6 & 2 sprite Kiếm sĩ |
| **Tháp Bóng Tối, Túi đồ Tinh thạch, Tướng, Đội hình tổng, Nhiệm vụ ngày, Bảng xếp hạng, Chiêu mộ trừ tiền/Pity** | **Giao diện xem trước (dữ liệu mẫu)** | Hằng số tĩnh trong [`../apps/game-client/src/hub-data.ts`](../apps/game-client/src/hub-data.ts) |

---

## 2. Luồng khởi động & Điều hướng Scene (Phaser 3)

Game web chạy 6 scene Phaser được kiểm soát chuyển cảnh nghiêm ngặt bởi máy trạng thái trong [`../apps/game-client/src/navigation.ts`](../apps/game-client/src/navigation.ts):

```mermaid
flowchart LR
    Boot[BootScene] --> Preload[PreloadScene]
    Preload --> Login[LoginScene]
    Login -->|"?play=bay hoặc bấm Chơi thử"| Bay[BayScene - Vịnh Triều Đen]
    Login -->|"Đăng nhập / Auto-refresh"| Menu[MainMenuScene - Hub 9 trang]
    Menu -->|"Chuẩn bị ra trận"| Bay
    Menu -->|"Vào khu thử nghiệm"| World[GameWorldScene - Sân 2.5D]
    Bay -->|"Rời chiến dịch"| Menu
    Bay -->|"Nếu là khách"| Login
    World -->|"Về bến viễn chinh"| Menu
```

1. **`BootScene`**: Chuyển ngay sang `PreloadScene`.
2. **`PreloadScene`**: Nạp 2 ảnh nền nhân vật khởi đầu (`swordsman-male.png`, `swordsman-female.png`), hiển thị thanh tiến trình, sau đó gọi `POST /api/v1/auth/refresh` (dựa trên cookie phiên nếu còn hạn) rồi chuyển sang `LoginScene`.
3. **`LoginScene`**:
   - Nếu URL có `?play=bay`, tự động xóa query param và mở thẳng **Vịnh Triều Đen** ở chế độ khách (5 ải).
   - Nếu đã có phiên đăng nhập hợp lệ, chuyển thẳng vào `MainMenuScene`.
   - Ngược lại hiển thị nút **Chơi thử Vịnh Triều Đen** và form **Đăng nhập / Tạo tài khoản** (yêu cầu mật khẩu từ `12–128` ký tự).
4. **`MainMenuScene`**: Tải tiến độ tài khoản (`GET /api/v1/campaign/bay`, đồng thời gửi bù biên nhận trận đấu còn kẹt trong `localStorage` nếu có) rồi mount giao diện `HubUI`.
5. **`GameWorldScene`**: Sân thử nghiệm góc nhìn đẳng cự 2.5D vẽ lưới `6×6` bằng công thức `toIsometric()` và đặt 2 sprite Kiếm sĩ Nam/Nữ co giãn theo kích thước màn hình.
6. **`BayScene`**: Màn chiến dịch chiến đấu thời gian thực của **Vịnh Triều Đen**.

---

## 3. Main Hub (`Bến Viễn Chinh`) — 9 màn hình & Hộp thoại

Thanh điều hướng trên (`hub-topnav`) và thanh dock dưới (`hub-dock`) điều phối 9 trang trong [`../apps/game-client/src/hub.ts`](../apps/game-client/src/hub.ts):

1. **Thanh hồ sơ đầu trang (`profile`)**: Hiển thị tên nhân vật mẫu **Hải Lam** (Lv. 48, Hạng **D**, Swordmaster), thanh EXP mẫu và **số dư thật của tài khoản** gồm *EXP chiến dịch*, *Vàng*, *Kim cương* (cộng từ thắng ải và nhận Rương AFK).
2. **`Bến Viễn Chinh` (`hub`)**:
   - Thẻ giới thiệu vùng biển và nút vào thẳng `Bản Đồ Phiêu Lưu`.
   - **Bảng tin (`Noticeboard`)**: lối tắt đến Nhiệm vụ ngày (mẫu `1/3`), hộp thoại **Thưởng AFK** (thật), sự kiện **Lễ Hội Thủy Triều** (xem trước), và banner chiêu mộ sự kiện.
   - Ba thẻ điểm đến: *Bản Đồ Phiêu Lưu*, *Tháp Bóng Tối*, *Thương Hội*.
3. **`Bản Đồ Phiêu Lưu` (`adventure`)**:
   - Hiển thị 3 vùng trên bản đồ:
     - **Vịnh Triều Đen** (15 ải từ `1–1` đến `1–15`): **chơi thật hoàn toàn**.
     - **Rừng Sương Mù** (2 ải: *Lối Mòn Cổ*, *Tàn Tích Rễ Cây*) và **Dãy Hắc Vân** (1 ải: *Cổng Hắc Vân*): chỉ xem trước danh sách ải (`open:challenge-stage`).
   - Nút gạt **Tự vượt ải (`Auto Progression`)** lưu tùy chọn vào `localStorage['thk.preview.auto']`.
   - Với mỗi ải, hiển thị lực chiến đề xuất, thưởng vàng/EXP mỗi trận thắng, và trạng thái *Thưởng lần đầu · Kim cương* (đánh dấu *Đã nhận* nếu `order <= save.clears`).
4. **`Tháp Bóng Tối` (`tower`)**: Xem trước tầng đã vượt (`17`), danh sách tầng `15–20` (boss mỗi 10 tầng), thưởng ước tính, đội hình 6 tướng và hộp thoại **Bảng xếp hạng mẫu** (*Sao Mai 54, Linh Vũ 51, Mộc San 48*).
5. **`Thương Hội` (`guild`)**:
   - Hai tab banner: **Chiêu mộ thường (`Khế Ước Viễn Chinh`, 120 ◆, bảo đảm 30)** và **Sự kiện giới hạn (`Lễ Hội Thủy Triều`, 160 ◆, bảo đảm 50)**.
   - Tải bảng hạng và tỷ lệ từ `GET /api/v1/config/recruitment`. Máy chủ lọc bỏ các hạng vượt quá giới hạn Job của hồ sơ mẫu (`Job 2 → hạng tối đa B`) và chuẩn hóa phần còn lại về **10.000 điểm cơ bản (100,00%)**.
   - Nút `Chiêu mộ ×1`, `Chiêu mộ ×10`, `Lịch sử chiêu mộ`, `Xem hiệu ứng chiêu mộ` chỉ là hộp thoại xem trước, **không trừ kim cương và không ghi lịch sử**.
6. **`Tướng` (`heroes`) & `Đội hình` (`formation`)**: Hiển thị 6 tướng mẫu và lực chiến từng người (`Hải Lam 7.860`, `Kael 4.850`, `Orin 4.230`, `Sable 2.980`, `Nera 2.960`, `Lyra 1.980`).
7. **`Túi đồ` (`inventory`)**: Hiển thị số dư **Vàng** và **Kim cương** thật của tài khoản cùng vật phẩm mẫu **Tinh thạch (`24`)** và nút mở Rương AFK.
8. **`Nhiệm vụ` (`quests`)**: Hiển thị 3 nhiệm vụ ngày mẫu (*Vượt 5 ải chiến dịch*, *Thử thách Tháp Bóng Tối*, *Chiêu mộ một tướng*).
9. **`Thêm` (`more`)**: Mở bảng **Hạng phiêu lưu (F → SSS)**, hộp thoại sự kiện, nút vào **Sân thử nghiệm 2.5D** (`GameWorldScene`), và nút **Đăng xuất**.

---

## 4. Hệ thống chiến đấu Vịnh Triều Đen (`BayCombat`)

Toàn bộ mô phỏng trận đánh nằm trong [`../packages/shared-utils/src/bay-combat.ts`](../packages/shared-utils/src/bay-combat.ts) và cấu hình ở [`../packages/shared-utils/src/bay-rules.ts`](../packages/shared-utils/src/bay-rules.ts). Client và Server chạy **cùng một code mô phỏng** với bước thời gian cố định **`STEP = 1/30` giây** (30 ticks/giây).

### 4.1. Đội hình 6 ô & 6 tướng cố định

Trước khi bấm **Ra trận**, người chơi có thể bấm đổi chỗ 2 ô bất kỳ trong 6 vị trí:
- **3 tuyến ngang**: Tuyến **Trước** (`x = 35`), Tuyến **Giữa** (`x = 23`), Tuyến **Sau** (`x = 11`).
- **2 làn dọc**: Làn **Trên (`lane = 0`, ↑)** và Làn **Dưới (`lane = 1`, ↓)**.
- Thứ tự đội hình được lưu trên trình duyệt tại `localStorage['thk.blackwater.v1.<key>.slots']`.

| ID | Tướng | HP | ATK | Tầm đánh | Kỹ năng định kỳ (`technique`) | Tuyệt kỹ (`100` nộ) |
| --- | --- | --- | --- | --- | --- | --- |
| `0` | **Hải Lam** | 590 | 24 | 11 | Đánh mục tiêu (`1.65× ATK`) | **Liệt Trảm**: `4× ATK` lên mục tiêu |
| `1` | **Kael** | 730 | 18 | 10 | Đánh mục tiêu (`1.65× ATK`) | **Phá Thế**: ưu tiên nhắm *Hộ Vệ*; đánh `4× ATK`, gắn ấn **vỡ giáp 3s (+20% sát thương nhận)**, và **ngắt ngay Quét neo** nếu boss đang vận chiêu! |
| `2` | **Sable** | 405 | 22 | 12 | Đánh mục tiêu (`1.65× ATK`) | **Ảnh Kích**: `4× ATK` lên mục tiêu |
| `3` | **Orin** | 380 | 22 | 39 | Đánh lan toàn bộ địch **cùng làn với mục tiêu** (`1.3× ATK`) | **Tinh Lạc**: `3× ATK` lên **toàn bộ địch còn sống** |
| `4` | **Nera** | 420 | 24 | 42 | Đánh mục tiêu (`1.65× ATK`) | **Xuyên Vân**: `6× ATK` đơn mục tiêu (dồn sát thương cực mạnh) |
| `5` | **Lyra** | 410 | 16 | 36 | Đánh thường tự chuyển sang **hồi 32 máu** cho đồng đội % máu thấp nhất nếu máu < 88%; kỹ năng hồi **38 máu** cho toàn bộ đồng minh **cùng làn** | **Thủy Ân**: hồi **90 máu** cho **toàn bộ đồng minh còn sống** |

### 4.2. Luật Nộ, Đánh thường, Mục tiêu & AI

- **Khởi đầu trận**: Cả 6 tướng bắt đầu với **`25` nộ**, hồi chiêu đầu `id * 0.15s`, bộ đếm `technique` `3.5 + id * 0.36s`.
- **Tích nộ**:
  - Tướng đánh thường hoặc dùng `technique` nhận **`+12` nộ**.
  - Tướng chịu đòn đánh từ địch nhận **`+8` nộ**.
  - Đủ **`100` nộ** có thể bấm nút chân dung để thi triển tuyệt kỹ (tiêu 100 nộ).
- **Chọn mục tiêu**:
  - Người chơi có thể bấm trực tiếp vào sprite địch trên canvas hoặc nút mục tiêu dưới HUD để đánh dấu **`focus`**. Khi còn sống, mọi tướng phe ta đều ưu tiên tấn công mục tiêu `focus` (trừ lúc Lyra hồi máu và lúc Kael dùng Phá Thế ưu tiên ngắt boss).
  - Nếu không có `focus`, AI tính khoảng cách: `|other.x - unit.x| + |other.lane - unit.lane| * 9` và chọn kẻ gần nhất.
- **Tự dùng tuyệt kỹ (`Auto ultimates`)**:
  - Khi bật `Auto`, hệ thống tự tung tuyệt kỹ ngay khi đủ 100 nộ — **ngoại trừ Kael (`id = 1`) khi Boss Hộ Vệ đang còn sống**: Kael sẽ chủ động **giữ nộ** và chỉ tự tung Phá Thế đúng lúc Boss đang giơ mỏ neo (`castLeft > 0`)!

### 4.3. Quái địch, Boss Hộ Vệ & Quét neo

Có 4 loại kẻ địch (HP của mọi quái ở ải `stage` tăng theo công thức `round(baseHp * (1 + (stage - 1) * 0.075))`):

| Mã | Tên | HP gốc | ATK | Tầm | Hành vi đặc biệt |
| --- | --- | --- | --- | --- | --- |
| `raider` | Hải tặc | 285 | 16 | 11 | Tiền tuyến cận chiến (`x = 73 + floor(i/2)*13`). |
| `gunner` | Tay nỏ | 220 | 21 | 39 | Bắn tầm xa từ tuyến sau (`x >= 73`). |
| `diver` | Kẻ tập kích | 295 | 22 | 11 | Xuất phát ngay tại **`x = 17`** (thọc thẳng vào tuyến giữa/sau của đội ta!). |
| `warden` | **Hộ Vệ** (Boss) | 1970 | 28 | 15 | Xuất hiện ở các ải **1-5, 1-10, 1-15**. |

- **Cơ chế Boss *Quét neo* (`Anchor Sweep`)**:
  - Khi sóng quái có `warden` xuất hiện, đồng hồ `bossClock` khởi đầu từ `4.5s`.
  - Hết `bossClock`, boss đứng yên **vận chiêu trong `2.0s` (`castLeft = 2`)**, chọn làn (`0` hoặc `1`) có nhiều tướng ta còn sống hơn (bằng nhau chọn làn trên `0`), hiện dải cảnh báo đỏ trên sân và banner `⚠ Quét neo · Bấm Phá Thế!`.
  - Nếu không bị ngắt sau 2 giây: giáng đòn **`175` sát thương** lên toàn bộ đồng minh ở làn đó và đặt lại `bossClock = 7s`.
  - Nếu bị **Kael** dùng *Phá Thế* ngắt trúng: hủy đòn quét, tăng bộ đếm `interrupts`, đặt `bossClock = 8s` và hiển thị thông báo `✦ Kael đã ngắt Quét neo` trong 4s.
- **Điều kiện thắng / thua**: Qua hết tất cả đợt quái của ải → **Chiến thắng**; toàn đội gục hoặc vượt quá **`90` giây mô phỏng (`2700` ticks)** → **Thất bại**.

### 4.4. Bảng thưởng 15 ải Vịnh Triều Đen & Xác thực máy chủ

- **Mỗi lần thắng**: nhận **Vàng** (`3.200` ở 1-1 tăng dần đến `10.500` ở 1-15) và **EXP** (`120 + stage * 35 + (boss ? 180 : 0)`, từ `155` ở 1-1 đến `825` ở 1-15).
- **Lần vượt đầu tiên (`stage === bayClears + 1`)**: nhận thêm **Kim cương** (`30–59 ◆` cho ải thường; `100 ◆` cho 1-5; `150 ◆` cho 1-10 và 1-15). Ràng buộc unique index `BayAttempt_first_clear` đảm bảo không bao giờ cộng kim cương lần 2 cho cùng 1 ải.
- **Chống gian lận & Phục hồi mất mạng**:
  1. Trước khi chạy trận, client gọi `POST /campaign/bay/start` với UUID ngẫu nhiên, số ải (`<= bayClears + 1`) và đội hình 6 ô.
  2. Trong trận, mọi thao tác người chơi được ghi thành mảng lệnh `[tick, kind, value]` (tối đa 720 lệnh).
  3. Khi kết thúc trận, client lưu payload vào `localStorage['thk.blackwater.v1.<userId>.receipt.<uuid>']` trước khi gọi `POST /campaign/bay/finish`. Nếu rớt mạng hoặc tắt tab, lần đăng nhập/tải lại sau sẽ tự gửi bù để chốt thưởng.
  4. Máy chủ khởi tạo lại `BayCombat`, chạy lại đúng số `ticks` và `commands`, kiểm tra thời gian thực tế đã trôi qua phải `>= (model.elapsed * 1000) / 3 - 150ms` (tối đa tốc độ ×3), rồi mới ghi kết quả trong transaction khóa dòng `Account`.

---

## 5. Hệ thống Rương AFK (`AfkModule`)

- **Điều kiện mở khóa**: Thắng ít nhất ải **1-1** (`bayClears >= 1`). Thời điểm hoàn thành lần đầu ải 1-1 chính là `periodStart` của kỳ tích lũy đầu tiên.
- **Tốc độ tích lũy theo ải cao nhất `n`**:
  - **Vàng/phút** = `12 + 3 × n` (tại 1-1: `15/phút`; tại 1-15: `57/phút`).
  - **EXP/phút** = `2 + n` (tại 1-1: `3/phút`; tại 1-15: `17/phút`).
- **Giới hạn & Tính lũy tiến theo mốc**:
  - Rương tích lũy tối đa **8 giờ (`28.800.000 ms`)** tính từ `periodStart` (thời điểm nhận thưởng lần trước hoặc thời điểm thắng lần đầu 1-1).
  - Trong [`../apps/game-server/src/afk-rewards.ts`](../apps/game-server/src/afk-rewards.ts), nếu trong khoảng 8 giờ người chơi vượt qua các mốc ải mới (`1-1`, `1-2`, `1-3`...), hàm `accrue()` **chia nhỏ thời gian thành từng đoạn giữa hai lần vượt ải đầu tiên** và áp dụng đúng mức thưởng của từng giai đoạn (không tính hồi tố mức ải cao cho thời gian trước khi vượt ải!).
- **Bảo toàn phần dư lẻ & Chống nhận đúp**:
  - Số lẻ nhỏ hơn 1 vàng hoặc 1 EXP (tính theo đơn vị `1/60.000` phút) được lưu vào `goldRemainder` và `experienceRemainder` trong bảng `AfkClaim` để cộng tiếp vào kỳ sau.
  - Client lưu `periodStart` vào `sessionStorage` khi bấm nhận; nếu bị đứt kết nối giữa chừng hoặc 2 trình duyệt cùng bấm nhận một kỳ, yêu cầu gửi lại cùng `periodStart` nhận lại đúng biên nhận cũ mà không cộng tiền hai lần.
