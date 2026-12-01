# Tinh Hải Ký — Art Bible (v1.0)

## 1. Tầm nhìn mỹ thuật (Art Direction)
- **Định hướng cốt lõi:** *Premium Oriental Maritime Fantasy Anime RPG*
- **Không khí chủ đạo:** Hải cảng viễn chinh huyền ảo phương Đông, kết hợp kiến trúc gỗ chạm khắc, mái ngói ngọc bích, đồng cổ, la bàn thiên văn và ánh sáng bình minh / hoàng hôn trên đại dương.
- **Phong cách thể hiện:** Hand-painted digital gouache & cel-shaded anime illustration (đồng nhất với `meridian-harbor.webp`, `meridian-guild.webp`, `tide-chart.webp`).

## 2. Hệ thống bảng màu (Color System)
### Bảng màu chính
| Vai trò | Mã màu | Mô tả |
| --- | --- | --- |
| Deep Ocean | `#102B36` | Nền đại dương sâu, khung HUD chính |
| Abyss Ocean | `#07161E` | Nền tối sâu, bóng đổ viền khung |
| Ocean Jade | `#287D83` | Ngọc biển, mái ngói, điểm nhấn tương tác |
| Seafoam Jade | `#78D8C8` | Ánh sáng ma thuật thủy triều, thanh EXP |
| Antique Gold | `#D4B378` | Viền đồng/vàng cổ, hoa văn thiên văn |
| Bright Gold | `#FFE4A3` | Tiêu đề, nút hành động chính, ánh sáng nổi |
| Parchment | `#F3E3C0` | Văn bản chính, giấy da cuộn |
| Dark Wood | `#593F30` | Gỗ cổ chạm khắc, thanh điều hướng dưới |

### Bảng màu phụ & Cảnh báo
- **Crimson Seal (`#9E3729`):** Dấu ấn thủ lĩnh (Boss), thông báo khẩn, thanh HP Boss.
- **Twilight Amethyst (`#6D4C9E`):** Bối cảnh Tháp Bóng Tối, ma thuật tinh tú.

## 3. Quy chuẩn phẩm chất (Rarity Tiers)
| Hạng | Tên cấp khung | Màu viền chính | Đặc điểm khung |
| --- | --- | --- | --- |
| `F`, `E`, `D` | Sắt thô / Ngọc nhạt | `#B6C3C8` / `#87CFAB` / `#72BADC` | Khung kim loại gọn, góc đinh tán đơn |
| `C` | Đồng cổ | `#A29BE3` | Khung đồng chạm góc vát, ánh nhẹ |
| `B` | Bạc ngọc | `#D594ED` | Khung bạc ngọc bích, viền sáng hai lớp |
| `A` | Pha lê tím | `#F7C76F` | Góc đính tinh thể, hào quang ấm |
| `S` | Vàng ma thuật | `#FF996C` | Khung vàng chạm khắc nổi, ánh hổ phách |
| `SS` | Vàng đỏ chạm khắc | `#F58AB5` | Hoa văn sóng lửa, hào quang kép |
| `SSS` | Thần thoại thiên văn | `#FFE4A3` | Khung thiên cầu tinh tú, vầng sáng đa sắc |

## 4. Quy chuẩn ánh sáng, góc nhìn & đổ bóng
- **Ánh sáng chính:** Warm golden sun / lantern key light từ trên-phải hoặc trung tâm, kết hợp seafoam bounce light từ mặt biển.
- **Góc nhìn môi trường:** 3/4 elevated 2.5D diorama cho Bến cảng, Đấu trường và Bàn chiến thuật; top-down nghiêng nhẹ cho Hải đồ phiêu lưu.
- **Đổ bóng nhân vật:** Đổ bóng mềm hình elip dưới chân (`rgba(5, 14, 20, 0.58)`), giữ nguyên silhouette và trang phục của bộ Chibi hiện có.

## 5. Quy chuẩn vật liệu, đường nét, icon & khung
- **Chất liệu:** Gỗ cổ đánh vecni, đồng thau xước nhẹ, giấy da ngả vàng, ngọc bích phát sáng nội tại, pha lê sắc cạnh.
- **Độ dày đường nét (Icon/VFX):** Viền ngoài 2–3px sẫm (`#10212D`), chi tiết trong 1–1.5px; mọi icon có nền trong suốt và hướng sáng nhất quán từ trên-trái.
- **Khung 9-slice & Popup:** Kết hợp viền ngoài vàng cổ + viền mảnh trong suốt bên trong + họa tiết góc + crest trên đỉnh tiêu đề.

## 6. Quy chuẩn Animation & Motion
- **Môi trường:** Nhịp chậm thư thái (`cloudDrift` 34s, `seaShimmer` 6s, `lanternGlow` 3.2s, `heroIdle` 3.4s).
- **Tương tác & Triệu hồi:** Phản hồi bấm tức thì (`140ms`), chuỗi Gacha 3 pha (`charging` -> `burst` -> `cardFlipReveal`), luôn hỗ trợ nút **Bỏ qua** và `prefers-reduced-motion`.
