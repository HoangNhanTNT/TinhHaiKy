# Đồng đội, đội hình và chiêu mộ theo nghề

## Giao diện nhân vật Hắc Ấn Mê Cung

Từ Đại Sảnh Tro, chọn **Đồng đội** để xem danh sách. Chạm vào một thẻ để mở hồ sơ, hoặc chọn **Đội hình** để chỉnh sáu vị trí. Ba ảnh dưới được chụp trực tiếp từ Godot 4.7.2 trên hồ sơ kiểm thử.

[Danh sách đồng đội](character-ui-preview/dong-doi.webp) · [Hồ sơ và khảm ngọc](character-ui-preview/ho-so.webp) · [Sân đội hình](character-ui-preview/doi-hinh.webp)

| Phần | Cách sử dụng và nguồn dữ liệu |
| --- | --- |
| Danh sách | Tìm tên, chọn hàng ở mép phải, lọc lớp gốc, nghề hiện tại, vai trò, phẩm chất và sở hữu. Có thể sắp theo lực chiến, cấp, phẩm chất, ngày nhận. Thẻ chưa sở hữu mở hồ sơ trong thư tịch. |
| Hồ sơ | Hình toàn thân, cấp, EXP, sao và lực chiến dùng dữ liệu của nhân vật đang chọn. Hai mũi tên chuyển nhân vật. Tám tab cập nhật bảng bên phải. Trên màn hình dọc hẹp, bảng chuyển xuống dưới hình. |
| Kỹ năng và nghề | Đọc chiêu, hệ số, mục tiêu, thời gian hồi và năng lượng từ bộ chiêu đang dùng. Mỗi chiêu học riêng từ cấp 1 đến 10. Hiệu lực tăng 8% mức gốc mỗi cấp; giá bước đầu là 30 vàng và 1 nguyên liệu. Chuyển nghề chủ tướng dùng hai nhánh và các điều kiện đang vận hành trong Godot. |
| Trang bị và trưởng thành | So sánh HP, ATK và lực chiến khi mặc hoặc tháo phụ kiện. Chuyển món đang dùng cần xác nhận. Đột phá dùng công thức nguyên liệu bậc màu. Tab thức tỉnh nối với tiến hóa đồng đội bằng mảnh qua Sao, Trăng và Mặt Trời. |
| Ngọc | Dùng 12 nguyên liệu để chế một viên cấp 1. Ghép 3 viên cùng loại, cùng cấp để lên một cấp, tối đa cấp 5. Mỗi phụ kiện có một ô cho mỗi loại; ngọc theo món khi chuyển người mặc. Hồng ngọc cho EXP, hổ phách cho vàng. Mỗi cấp cộng 1 đơn vị tương ứng khi người mang dự trận thắng chiến dịch hoặc di tích. |
| Bảo vật | Mỗi nhân vật có thể đúc Ấn Đăng Cổ rồi nâng đến cấp 5. Chi phí từng bước là 24, 48, 72, 96, 120 nguyên liệu. Mỗi cấp cộng 1 nguyên liệu trong những trận thắng nói trên. |
| Đội hình | Chạm hoặc kéo thẻ để thay vị trí. Xem lực chiến đội dự kiến khi chỉnh, lưu một trong ba đội hoặc dùng đội đã lưu cho trận kế tiếp. Chủ tướng luôn chiếm một vị trí. |

**Phạm vi.** Bản này dùng một ô phụ kiện theo dữ liệu Godot. Mỗi bản sao phụ kiện có cấp cường hóa +0 đến +15. Mỗi bước thêm 2,5 điểm phần trăm HP và ATK gốc khi mặc; bước đầu tốn 40 vàng và 3 nguyên liệu. Chi phí cả hai loại tăng theo số thứ tự bước. Nút Nhanh tính tổng giá tới cấp cao nhất đủ trả. Xác nhận hiển thị LC của người mặc; món trong kho dùng LC giả định của nhân vật đang xem. Trang phục riêng cho cả 42 nghề và biểu tượng riêng cho từng nhánh nghề cũng còn thiếu. Hiện ảnh toàn thân và chân dung lấy theo nhân vật, huy hiệu nghề theo sáu lớp gốc. Bản Phaser là dự án riêng.

**Tệp mới.** Thư mục `art/sanctum/` có tranh sảnh tinh tú, hai bảng biểu tượng, viền trong suốt, nền khắc và bộ khung bốn màu, cùng tệp nhập Godot. Hình được tạo riêng bằng công cụ sinh ảnh, sau đó tách và nén cho game. `game/party/sanctum_art.gd` quản lý tài nguyên, `hero_card.gd` vẽ thẻ, `reliquary.gd` xử lý chế tác và khảm ngọc, `data/party/reliquary.json` chứa quy tắc. `tests/sanctum.gd` kiểm tra luồng mới.

**Tệp cập nhật.** `game/party/crew.gd`, `crew_ui.gd`, `character_detail.gd`, `formation_tile.gd`, `formation_view.gd`, `game/guild/guild_ui.gd`, `game/main.gd`, `game/progress.gd` và `tests/party_management.gd`.

**Kiểm chứng.** Đã chạy các bài kiểm tra Godot về hồ sơ cũ, chiến đấu, quản lý đội, 126 bộ nhân vật, bố cục ngang và giao diện mới. Bài kiểm tra giao diện mới có 155 điều kiện, bao gồm thiếu vật phẩm, lưu thất bại, tải lại, đổi tab, thẻ chưa sở hữu, thưởng theo thành viên tham chiến, cùng các cỡ 1920×1080, 844×390, 667×375 và 390×844. Thời gian dựng nội dung tab trung bình khoảng 46 ms trong lượt kiểm tra đồ họa DEBUG trên PC. Cần đo trên điện thoại thật để xác nhận hiệu năng thiết bị.


## Luồng chơi Godot

Từ Công Hội, chọn banner và kiểm tra tỷ lệ trước khi dùng Lệnh. Màn kết quả dẫn thẳng tới Đồng đội. Một đồng đội mới mang nhãn NEW cho đến khi người chơi mở hồ sơ. Nhân vật trùng trở thành mảnh. Đội hình đã lưu chỉ thay đổi khi người chơi chủ động lưu hoặc kích hoạt một bản xếp mới.

Danh sách sở hữu hỗ trợ tìm theo tên, lọc phẩm chất, nghề chiến đấu, Sao/Trăng/Mặt Trời, trong đội/dự bị và khả năng nâng cấp. Sáu tiêu chí sắp xếp có hai chiều. Hồ sơ có chuyển nhân vật trước/sau, nguồn chỉ số, huấn luyện, tiến hóa, kỹ năng thực tế của chiến dịch và phụ kiện. Hệ thống kỹ năng hiện tăng theo bậc nghề. Chiến dịch chưa có nguyên tố, cấp kỹ năng độc lập, phẩm chất phụ kiện hoặc hiệu ứng bộ. Đấu trường 6v6 thử nghiệm và đội web dùng dữ liệu mô phỏng riêng.

### Chỉ số và mặc định

- HP và ATK bằng chỉ số nghề cơ bản nhân với `1 + 0,105 × (level − 1) + 0,24 × (bậc nghề − 1) + 0,08 × (tiến hóa − mức ban đầu) + 0,22 khi đeo phụ kiện`.
- Lực chiến tạm tính bằng `round(1 × HP + 8 × ATK / số giây giữa hai đòn thường)`. Tổng lực chiến là tổng của các thành viên được xếp. Game tính lại từ hồ sơ khi hiển thị và bắt đầu trận.
- Giữ trần cấp đồng đội bằng cấp nhân vật chính. Ở cấp L, ngưỡng EXP là `45 + 12 × (L − 1)`. Chi phí vàng một cấp là `ceil((24 + 16 × L) × phần EXP còn thiếu / ngưỡng EXP)`. Huấn luyện nhiều cấp cộng giá từng bước. Thành viên xuất trận nhận thêm 25% EXP phần thưởng, làm tròn xuống. AFK dùng đội hình đang lưu. EXP dư ở trần được giữ lại.
- Có 3 đội hình độc lập. Mỗi đội gồm nhân vật chính và tối đa 5 đồng đội trên 3 tuyến. Tự xếp ưu tiên vai trò rồi đến lực chiến. Bản xếp nháp chỉ áp dụng khi lưu. Trận đang chạy giữ ảnh chụp đội hình và xét đúng người nhận EXP khi kết thúc.
- Bốn phụ kiện cũ dùng chung một loại ô và cùng hệ số. Mỗi bản rơi ra có ID riêng. Việc chuyển một bản đang đeo cần xác nhận. Hồ sơ cũ giữ đúng nhân vật, vị trí và bản phụ kiện đã đeo.

## Công Hội trước bản mở rộng

Phần dưới ghi lại phiên bản 9 đồng đội. [Bản mở rộng](CHARACTER_EXPANSION.md) ghi lại cấu hình hiện hành gồm 42 nghề, 126 đồng đội và phép mô phỏng mới.

Tỷ lệ cơ bản của banner thường theo thứ tự F, E, D, C, B, A, S, SS, SSS là **20%, 20%, 20%, 15%, 12%, 8%, 3,5%, 1,2%, 0,3%**. Banner Cao Cấp dùng **35%, 30%, 20%, 10%, 4%, 1%** từ C đến SSS. Giới hạn nghề nhân vật chính vẫn là D/B/S/SSS. Banner chuyên chức lọc theo nhóm đã chọn. Màn tỷ lệ tính riêng xác suất phẩm chất, nghề trong từng phẩm chất, nghề tổng thể và từng đồng đội.

| Nhóm chiêu mộ | Trọng số nền | Đồng đội hiện có | Nghề chiến đấu |
| --- | ---: | --- | --- |
| Chiến Sĩ | 18 | Kael (D) | Fighter |
| Hộ Vệ | 15 | Torren (F), Hải Trấn (SSS) | Swordsman, Fighter |
| Cung Thủ | 14 | Nera (E), Hạ San (SS) | Archer |
| Pháp Sư | 13 | Orin (B) | Mage |
| Sát Thủ | 12 | Sable (C), Lam Vũ (S) | Rogue |
| Trị Liệu Sư | 10 | Lyra (A) | Priest |
| Hỗ Trợ / Nguyền Thuật Sư / Triệu Hồi Sư / Long Kỵ Sĩ | 8 / 5 / 3 / 2 | Chờ nhân vật đủ điều kiện | Có thể bổ sung ánh xạ nghề khi thêm đồng đội |

Mỗi phẩm chất hiện có đúng một đồng đội. Do đó khi đã chọn phẩm chất ở banner thường, nhân vật được xác định duy nhất. Khi thêm nhiều nhân vật cùng phẩm chất, máy chủ chọn nhóm nghề theo trọng số đã chuẩn hóa, rồi chọn nhân vật theo trọng số riêng (mặc định 100). Chẳng hạn banner Hộ Vệ ở bậc nghề 4 có Torren và Hải Trấn với tỷ lệ thường lần lượt 20/20,3 và 0,3/20,3.

Cấp một lần 10 Lệnh thường theo quy tắc cũ. Lệnh thường, Chuyên Chức, Cao Cấp đổi với giá 90, 180, 360 vàng. Hai ví mới bắt đầu từ 0. Banner giới hạn có cấu hình thời gian, danh sách giới hạn, nhân vật/nghề nổi bật, hệ số tăng tỷ lệ, loại Lệnh và nhóm bảo hiểm. Banner này đang tắt vì chưa có lịch và nhân vật sự kiện.

Máy chủ giữ năm bộ đếm độc lập trong mỗi nhóm banner. Các mốc 10/30/50/150/300 lần tương ứng B/A/S/SS/SSS. Khi nhiều mốc cùng tới hạn, máy chủ thực hiện mốc cao nhất. Kết quả tự nhiên cao hơn được giữ nguyên. Mốc vượt trần của danh sách hiện tại tạm dừng. Banner chuyên chức dùng chung bộ đếm giữa những nghề được chọn. Các lượt trong ×10 xử lý theo thứ tự.

Ví, sở hữu, tiến hóa và đội hình vẫn nằm trong hồ sơ Godot cục bộ. PostgreSQL giữ kết quả quay và bộ đếm. Với ứng dụng mới, lịch sử giữ tối đa 100 giao dịch mỗi hồ sơ (một giao dịch có 1 hoặc 10 thẻ). Số thứ tự giúp phát hiện lượt cũ đã ra khỏi cửa sổ lưu trữ. Khi nâng phiên bản cũ, máy chủ tái lập bộ đếm từ các biên nhận còn có và áp dụng giới hạn khi nhận giao dịch phiên bản mới. Hồ sơ cũ chưa ghi thời điểm gia nhập dùng lịch sử để khôi phục nếu có.

## Kiểm chứng xác suất

Mô phỏng ngoại tuyến chạy cùng hàm chọn kết quả của máy chủ, không đọc ví hoặc ghi hồ sơ. Ở bậc nghề 4 với banner thường, seed 20261201 và bộ sưu tập ban đầu trống, kết quả như sau.

| Lượt mỗi chế độ | SSS thường | SSS có bảo hiểm | Lượt chạm mốc | Mảnh/lượt thường | Mảnh/lượt có bảo hiểm |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 1,000 | 0.3000% | 0.5000% | 33 | 30.4600 | 30.9000 |
| 10,000 | 0.3300% | 0.5300% | 256 | 30.8940 | 31.9160 |
| 100,000 | 0.3160% | 0.5300% | 2,544 | 31.0090 | 31.9082 |
| 1,000,000 | 0.2991% | 0.5326% | 25,669 | 31.0066 | 31.9489 |

Báo cáo JSON ghi tỷ lệ và số lần trúng theo từng hạng, nghề, nhân vật, độ lệch theo điểm phần trăm, số lượt trên mỗi lần trúng và số mảnh trung bình. [Kết quả mô phỏng đầy đủ](../AFK-ANIME-RPG/docs/recruitment-simulation.json)

Chạy lại sau khi biên dịch game-server, từ thư mục AFK-ANIME-RPG dùng `node scripts/simulate-recruitment.mjs`. Có thể chọn `--tier 4 --banner job --job ranger --runs 100000`.

## Thành phần triển khai

| Thay đổi | Tệp |
| --- | --- |
| Scene và màn mới | `scenes/party/CrewManagement.tscn`, `game/party/crew_ui.gd`, `character_detail.gd`, `formation_view.gd`, `formation_tile.gd` trong cùng thư mục script |
| Dữ liệu và nghiệp vụ mới | `data/party/progression.json`, `game/party/crew.gd`, `game/party/formations.gd` |
| Tích hợp hiện có | `game/main.gd`, `game/progress.gd`, `game/battle.gd`, `game/guild/catalog.gd`, `recruitment.gd`, `guild_ui.gd`, `gateway.gd`, `widgets.gd`, `data/guild/companions.json` |
| Mỹ thuật mới | `game/guild/banner_art.gd`, `art/guild/recruitment-banner.png`, `recruitment-atlas.png`, `frame.png`, `legend-frame.png`, `gold-button.png`, `jade-button.png` |
| Máy chủ và cấu hình | `apps/game-server/src/guild-pool.ts` (mới), `native-guild.ts`, `packages/game-config/src/recruitment.json`, `database/schema.prisma` và hai migration `202612010001_job_recruitment`, `202612010002_guild_receipt_window` trong AFK-ANIME-RPG |
| Kiểm thử và công cụ | `tests/party_management.gd`, `tests/guild_recruitment.gd`, `apps/game-server/src/guild-pool.test.ts`, `api.integration.test.ts`, `scripts/simulate-recruitment.mjs`, `package.json`, `docs/recruitment-simulation.json` |
| Tài liệu | `README.md`, `game/README.md`, báo cáo này |

Progress sở hữu Crew, Formations và Guild. Giao dịch ghi thành công phát `crew.changed` hoặc `guild.changed` rồi đồng bộ danh sách, lực chiến và trang bị. Sân chiến dịch chụp dữ liệu khi bắt đầu trận. Không bổ sung autoload. Dữ liệu chiến đấu, tranh nhân vật, bảng nghề, EXP, túi đồ và tiến hóa dùng lại hệ thống đang hoạt động. Tranh banner và bộ giao diện Công Hội được tạo mới.

Các kiểm tra bao phủ chuyển save, huấn luyện nhiều cấp, phần EXP dư, xác nhận chuyển phụ kiện, lỗi ghi đĩa, mảnh trùng, mốc Trăng/Mặt Trời, kéo thả, chuyển đội và trả EXP theo đội xuất trận. Trong quá trình thử đã sửa lỗi truy vấn rỗng làm mất thẻ, giữ lượt chờ khi mất mạng và việc giao diện tham chiếu banner đã đóng. Bố cục được thử trong Godot trên Windows ở 320×568, 390×844, 844×390 và 1180×740. Kiểm chứng thiết bị điện thoại vật lý và đồng bộ ví Godot giữa nhiều thiết bị vẫn là phần việc riêng.
