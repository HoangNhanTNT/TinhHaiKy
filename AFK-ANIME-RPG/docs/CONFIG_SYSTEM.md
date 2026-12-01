# Cấu hình game

`packages/game-config/src/default.json` là cấu hình mẫu với `channel` là `development`. Cấu hình có phiên bản, sáu nghề gốc và bản dịch vi/en. Các danh mục skills, monsters, items và campaign khai báo kiểu cụ thể. Heroes, maps, combat, AI, AFK, equipment, summon, events, localization có chỗ dành riêng, chưa có số liệu cân bằng.

Dùng `validateConfig` để kiểm tra schema, phiên bản, ID duy nhất, Job cha ngay bậc trước, kỹ năng được tham chiếu, quái trong ải và thứ tự ải. Lỗi Zod có đường dẫn trường. Giữ ID bền vững và tăng phiên bản khi thay đổi dữ liệu. `GET /api/v1/config/default` trả mặc định theo phiên bản ứng dụng. Seed lưu snapshot tương ứng mà không ghi đè một phiên bản đã phát hành. Cơ chế quản trị phát hành và kích hoạt snapshot dành cho giai đoạn sau.

Các Redis key dùng tiền tố `auth:`, `player:`, `battle:`, `afk:`, `campaign:`, `leaderboard:`, `config:`. Các key là cache hoặc dữ liệu tạm thời, PostgreSQL vẫn giữ dữ liệu lâu dài.

## Hạng phiêu lưu và Thương Hội

`packages/game-config/src/recruitment.json` chứa mốc cấp, yêu cầu nhiệm vụ, giới hạn tuyển theo Job, hai banner, chi phí, mốc bảo đảm và trọng số phát triển. Máy chủ loại các hạng vượt giới hạn rồi chuẩn hóa tỷ lệ còn lại thành 10.000 điểm cơ bản. UI đọc từ `GET /api/v1/config/recruitment` và định dạng kết quả để hiển thị. Phase 0 chưa có API thực hiện chiêu mộ, chưa trừ tiền, chưa đổi pity và chưa ghi kết quả. Thông số banner chỉ dùng để kiểm tra giao diện.
