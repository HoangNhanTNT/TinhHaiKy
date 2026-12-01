# API v1

API local dùng `http://127.0.0.1:3000/api/v1`. Thành công có `{ data: ... }`. Lỗi có `{ error: { code, message } }`. Health trả payload sức khỏe ở cả 200 lẫn 503. Client gửi `Authorization: Bearer <token>` vào tuyến bảo vệ. Đăng nhập và đăng ký gửi JSON gồm `email` và `password`. Refresh và logout dùng cookie phiên. Đăng ký yêu cầu mật khẩu 12–128 ký tự.

| Tuyến                    | Quyền và kết quả                                                              |
| ------------------------ | ----------------------------------------------------------------------------- |
| GET /health              | Public. App, database, Redis, version                                         |
| GET /config/default      | Public. Cấu hình phát triển đã xác thực                                       |
| GET /config/recruitment  | Public. Bảng thăng hạng, giới hạn Job, phí và tỷ lệ xem trước theo banner/Job |
| POST /auth/register      | Public. Tài khoản, access token, refresh cookie, 201                          |
| POST /auth/login         | Public. Đăng nhập người chơi, 200                                             |
| POST /auth/refresh       | Cookie người chơi, xoay token, 200                                            |
| POST /auth/logout        | Cookie hoặc Bearer người chơi, hủy phiên, 200                                 |
| GET /users/me            | Người chơi. ID và email                                                       |
| GET /players/me          | Người chơi. ID tài khoản và hồ sơ theo server                                 |
| POST /admin/auth/login   | Tài khoản quản trị, token và cookie riêng                                     |
| POST /admin/auth/refresh | Cookie quản trị                                                               |
| POST /admin/auth/logout  | Cookie hoặc Bearer quản trị                                                   |
| GET /admin/me            | Quản trị. Hồ sơ, vai trò và quyền                                             |
| GET /admin/dashboard     | Quản trị có `dashboard:read`. Tình trạng và phiên bản cấu hình                |

Socket.IO namespace `/battle`, đường dẫn transport `/socket.io`. Truyền access token người chơi trong `auth.token`. Sự kiện `heartbeat` nhận `{ nonce: string }` và xác nhận với `{ data: { nonce, sessionId, serverTime } }`. Phản hồi kiểm tra sự kiện dùng cấu trúc lỗi chung. Các hợp đồng điều lệnh và kết quả trận nằm ở `packages/shared-types`, chưa đăng ký handler.

## Chiến dịch Vịnh Triều Đen

Ba tuyến dùng phiên người chơi. Máy chủ nhận diện tài khoản từ phiên đăng nhập.

| Tuyến | Dữ liệu và kết quả |
| --- | --- |
| GET /campaign/bay | Trả về số ải đã vượt liên tiếp, vàng, EXP và kim cương. |
| POST /campaign/bay/start | Gửi UUID của trận, số ải 1–15 và sáu vị trí. Ải đã vượt và ải kế tiếp được vào trận. Gửi lại cùng yêu cầu trả cùng mã trận. |
| POST /campaign/bay/finish | Gửi mã trận, tổng bước mô phỏng và danh sách lệnh theo bước. Máy chủ chạy lại trận, kiểm tra thời lượng ở tốc độ tối đa ×3 và trả kết quả, thưởng cùng số dư. Gửi lại mã trận đã chốt trả biên nhận cũ và số dư hiện tại. |

Mỗi trận đã chốt có một bản ghi BayAttempt. Trong cùng giao dịch PostgreSQL, máy chủ khóa dòng Account trước khi xác nhận lần vượt đầu và cập nhật số dư. Một chỉ mục duy nhất giới hạn thưởng kim cương theo tài khoản và ải. Thua không cộng thưởng. Nếu mất phản hồi, trình duyệt giữ yêu cầu đang chờ theo tài khoản để gửi lại.

## Rương AFK

`GET /afk` trả số vàng, EXP hiện có, thời gian tích lũy, giới hạn tám giờ, ải cao nhất, tốc độ hiện tại và mốc mở kỳ `periodStart` theo mili giây. Cả hai tuyến AFK dùng phiên người chơi.

`POST /afk/claim` nhận đúng trường `periodStart` của rương đã xem. Máy chủ tính đến lúc nhận, ghi biên nhận và cộng vào ví trong cùng giao dịch với khóa dòng tài khoản. Hai yêu cầu cho cùng kỳ nhận cùng biên nhận. Kỳ mới bắt đầu lúc nhận thành công. Phần lẻ dưới một đơn vị được chuyển tiếp.
