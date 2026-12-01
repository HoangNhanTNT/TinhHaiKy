# Chú thích tài nguyên mỹ thuật (`art/`)

Thư mục `art/` lưu toàn bộ tài nguyên đồ họa gốc dùng cho **Tinh Hải Ký** (bản Godot 4.7 và đồng bộ sang `AFK-ANIME-RPG/apps/game-client/public/assets/` dưới định dạng `.webp`).

## 1. Nhân vật & Spritesheet hành động (`art/characters/`)

Mỗi file `*-sheet.png` có kích thước thống nhất **`1536 × 256` px** gồm **6 frame (`256 × 256` px/frame)** sắp xếp theo thứ tự:
`0: Idle` · `1: Move` · `2: Attack` · `3: Skill / Windup` · `4: Ultimate / Slam` · `5: Hit / Recoil`.

| Nhân vật / Quái | Ảnh gốc / Concept | Spritesheet 6 tư thế | Ghi chú nguồn |
| --- | --- | --- | --- |
| Kiếm sĩ Nam | `swordsman-male.png` | `swordsman-male-sheet.png` | Sinh từ `swordsman-male.png` qua `image-generator` + chuẩn hóa nền alpha. |
| Kiếm sĩ Nữ (**Hải Lam**) | `swordsman-female.png` | `swordsman-female-sheet.png` | Sinh từ `swordsman-female.png` qua `image-generator` + chuẩn hóa nền alpha. |
| **Kael** (Đấu sĩ) | `kael.webp` (Web) | `kael-sheet.png` | Sinh từ `kael.webp` qua `image-generator`. |
| **Lyra** (Tu sĩ) | `lyra.webp` (Web) | `lyra-sheet.png` | Sinh từ `lyra.webp` qua `image-generator`. |
| **Nera** (Cung thủ) | `nera.webp` (Web) | `nera-sheet.png` | Sinh từ `nera.webp` qua `image-generator`. |
| **Orin** (Pháp sư) | `orin.webp` (Web) | `orin-sheet.png` | Sinh từ `orin.webp` qua `image-generator`. |
| **Sable** (Thích khách) | `sable.webp` (Web) | `sable-sheet.png` | Sinh từ `sable.webp` qua `image-generator`. |
| **Hải tặc (`Raider`)** | `raider.webp` (Web) | `raider-sheet.png` | Sinh từ `raider.webp` qua `image-generator`, lật toàn bộ 6 frame quay trái. |
| **Tay nỏ (`Gunner`)** | Biến thể từ `raider` | `gunner-sheet.png` | Chuyển tông xanh hải quân + nỏ cầm tay cho địch tầm xa. |
| **Kẻ tập kích (`Diver`)** | Biến thể từ `raider` | `diver-sheet.png` | Chuyển tông tím vực sâu cho thích khách tập kích. |
| **Hộ Vệ Vực Sâu (`Warden`)** | `warden.webp` (Web) | `warden-sheet.png` | Tách khớp vai-mỏ neo & ghép 6 pose (`idle`, `move`, `attack`, `windup` báo đòn, `slam` quét neo, `hit`) từ `warden.webp` gốc. |

Ngoài ra `swordsman-job1-concept.png`, `swordsman-job1-chibi.png` và 2 file `.prompt.txt` lưu bản thiết kế concept ban đầu của lớp Kiếm sĩ.

## 2. Bộ Icon kỹ năng & trạng thái (`art/skills/`)

Gồm **14 icon `128 × 128` px** phong cách viền kim loại cel-shaded:
- Tuyệt kỹ & Kỹ năng 6 lớp tướng: `swordsman-ult.png`, `swordsman-skill.png`, `kael-ult.png`, `kael-skill.png`, `lyra-ult.png`, `lyra-skill.png`, `nera-ult.png`, `nera-skill.png`, `orin-ult.png`, `orin-skill.png`, `sable-ult.png`, `sable-skill.png`.
- Boss & Trạng thái: `warden-sweep.png` (*Quét neo*), `status-broken.png` (*Vỡ giáp*).

## 3. Bộ hiệu ứng chiến đấu VFX (`art/vfx/`)

Gồm **8 spritesheet `1024 × 256` px** (4 frame `256 × 256` / hiệu ứng):
- `vfx-slash-teal.png` (trảm kích ngọc lam), `vfx-impact-gold.png` (chấn kích phá thế vàng cam), `vfx-heal-aqua.png` (sóng hồi máu ngọc trai), `vfx-arrow-gale.png` (mũi tên gió xoáy), `vfx-starfall.png` (tinh thạch giáng lâm), `vfx-shadow-cross.png` (song đao chữ X bóng tối), `vfx-cutlass-red.png` (vết chém hải tặc), `vfx-anchor-sweep.png` (sóng thủy triều đỏ *Quét neo*).
