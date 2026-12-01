# Tinh Hải Ký · Bộ thử chiến đấu

## Chạy bản Godot

Mở `project.godot` bằng Godot 4.7 rồi nhấn F6 tại `scenes/combat/CombatArena.tscn`, hoặc nhấn F5 và chọn **Đấu trường 6v6**. Tắt **Tự tung Nộ**, chọn thẻ tướng, chạm đối thủ để tập trung đánh và bấm **Tung Nộ** khi đầy thanh. **Thử từng chiêu** mở hai nhân vật để thử từng động tác từ tám hướng. Thời lượng, tốc độ, hiệu ứng, âm thanh, số nổi và vùng trúng có thể điều chỉnh riêng.

## Thành phần

| Thành phần | Vị trí | Vai trò |
|---|---|---|
| Trận 6v6 và phòng thử | `scenes/combat/CombatArena.tscn`, `scenes/vfx/VFXPreview.tscn` | Chia sẻ bộ điều khiển giao diện và sân đấu |
| Tính kết quả | `scripts/combat/authority.gd`, `session.gd` | Mô phỏng 30 nhịp/giây, nhắm mục tiêu, thời điểm trúng, Nộ, trạng thái và truyền sự kiện |
| Chuyển động nhân vật | `scripts/animation/actor.gd`, `data/animations/crew.json` | Các khóa khung hình, tư thế, dịch chuyển và xoay trên AnimationPlayer của từng nhân vật |
| Hiệu ứng | `scripts/vfx/`, `assets/vfx/`, `art/vfx/tidal-signatures.webp` | Hình vẽ, âm thanh tổng hợp, tia, vệt chém, dấu báo trước chiêu, hai bộ phát hạt cho mức cao |
| Định nghĩa | `data/characters`, `jobs`, `skills`, `buffs`, `debuffs`, `vfx` | Quan hệ nhân vật, kỹ năng, tên Việt/Anh, thông số, hiệu ứng và thời điểm |
| Điểm vào bản gốc | `game/main.gd`, `game/battle.gd` | Sảnh, sân chiến dịch, đường vào đấu trường và bản web |
| Kiểm thử | `tests/combat_slice.gd`, `arena_network.gd`, `arena_frames.gd` | Toàn bộ bộ chiêu, trạng thái, kết nối hai tiến trình và thời gian hiển thị |

## Sáu bộ chiêu Job 1

| Nhân vật | Kỹ năng để thử | Dấu hiệu trong trận |
|---|---|---|
| Hải Lam · Kiếm sĩ | Tam Trảm, Hải Luân Trảm | Nhịp chém ba lần và cung kiếm xanh ngọc |
| Kael · Đấu sĩ | Liệt Địa, Thiên Thạch Quyền | Đường nứt dưới chân, cú giáng và chấn động |
| Orin · Pháp sư | Băng Lao, Tinh Vũ | Tinh thể giam mục tiêu, tinh tú rơi và nổ |
| Lyra · Tư tế | Kết Giới, Hải Đăng Hộ Mệnh | Khiên vòm, hoa hồi phục và dấu cộng trên đồng đội |
| Nera · Cung thủ | Phá Phong, Vạn Vũ Tiễn | Đường ngắm thẳng, loạt tên rơi từ trên cao |
| Sable · Thích khách | Ảnh Bộ, Dạ Sát | Biến mất, chọn điểm đáp phía sau mục tiêu, chém liên tiếp rồi rút về |

Mỗi bộ có đòn thường, ba chiêu chủ động, một nội tại có điều kiện và một Nộ. Ví dụ `sable_skill1` dùng chuyển vị, ưu tiên hàng sau và gây phá giáp. `lyra_skill2` tạo khiên trên đồng đội có tỷ lệ máu thấp nhất. Mỗi trạng thái lưu thời điểm hết hạn và giới hạn cộng dồn. Bộ hiển thị chọn tối đa ba biểu tượng ưu tiên cho mỗi tướng.

Sáu nghề khởi đầu có thể chơi. Dữ liệu có hồ sơ cho 42 nghề. 36 nghề sau còn cần bộ kỹ năng và hoạt ảnh riêng, trong đó có lối chơi lấy cắp hiệu ứng của Thief. Mẫu hiện tại dùng bộ khung chibi của dự án, biến đổi tư thế và âm tổng hợp. Tám hướng thử dùng xoay vị trí, hướng ngắm và lật hình. Mỹ thuật tám góc vẽ độc lập và âm thanh thu riêng thuộc mốc sau.

## Kiểm tra bằng Godot

Từ thư mục có `project.godot`, thay `godot` bằng đường dẫn chương trình trên máy nếu cần.

```text
godot --headless --editor --import --path .
godot --headless --path . --script res://tests/combat_slice.gd
godot --path . --resolution 1180x740 --max-fps 60 --script res://tests/arena_frames.gd
```

Để thử một máy chủ độc lập, mở hai tiến trình. Máy khách đầu tiên điều khiển đội. Máy chủ chốt thời điểm trúng và phần máu thay đổi, gửi sự kiện và trạng thái cho máy khách. Đấu trường này tách biệt với tài khoản và ví chiến dịch trên web.

```text
godot --headless --path . res://scenes/combat/CombatArena.tscn -- --arena-server
godot --path . res://scenes/combat/CombatArena.tscn -- --arena-connect=127.0.0.1
```

Bộ thử sáu nghề đạt 312 kiểm tra. Bài thử mạng xác nhận 12 nhân vật, sát thương, thay tốc độ và chế độ Nộ. Một lần đo bằng GTX 1050 tại 1180 × 740, giới hạn 60 FPS, lấy 180 khung/mức cho trung vị khoảng 16,7 ms và phân vị 95 khoảng 21–25 ms. Kết quả này áp dụng cho lần đo trên máy tính. Hiệu năng GPU điện thoại thực cần thử riêng.

## Kiểm tra bằng tay

- Trong phòng thử, lần lượt chuyển giữa sáu tướng, đổi hướng mục tiêu và phát đòn thường, nội tại rồi Nộ.
- Theo dõi dấu báo trước khi trúng. Thử đóng băng, độc, hồi máu, khiên và dịch chuyển khi mục tiêu ở sát biên.
- Trong đấu trường, chuyển giữa ba mức hiệu ứng và tốc độ. Dùng thẻ tướng để tung Nộ. Quan sát số máu và kết quả khi tắt VFX.
- Trên web, mở `/?play=tower` và `/?play=dungeons`. Kiểm tra các cụm 10 tầng, ngưỡng mở độ khó và túi nguyên liệu sau khi tải lại trang. Tài khoản lưu trên máy chủ. Bản khách lưu trong trình duyệt.
