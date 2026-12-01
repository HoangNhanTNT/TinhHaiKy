# Thông số kỹ thuật

| Thành phần             | Công nghệ                                              |
| ---------------------- | ------------------------------------------------------ |
| Workspace              | Node.js 22/24, pnpm Workspaces, TypeScript 5.9         |
| Game web               | Phaser 3.90, Vite 7, WebGL tự động với Canvas dự phòng |
| API                    | NestJS 11, Express 5, Socket.IO 4, Prisma 6            |
| Quản trị               | React 19, Vite 7                                       |
| Cơ sở dữ liệu và cache | PostgreSQL, Redis qua ioredis                          |
| Kiểm tra               | ESLint, Prettier, Vitest, Jest, Supertest, Playwright  |

API là modular monolith gồm Config, Database, Redis, Auth, Users, Players, Health, GameConfig, WebSocket và Admin. Worker là tiến trình riêng, quản lý kết nối Redis và xử lý tắt tiến trình. Gameplay tương lai dùng hợp đồng TypeScript dùng chung. Việc tính toán chiến đấu và phần thưởng thuộc máy chủ.

REST phiên bản v1. JSON tối đa 16 KB. Socket.IO giới hạn packet 8 KB. Rate limit REST mặc định 120 yêu cầu/phút/IP, mỗi tuyến xác thực giới hạn 12/phút/IP. Bộ đếm hiện nằm trong tiến trình API đơn. Trước khi chạy nhiều API instance, chuyển bộ đếm sang kho chia sẻ và tùy cấu hình tin cậy reverse proxy. Heartbeat giới hạn một lần mỗi giây trên mỗi socket.

Argon2id dùng bộ nhớ 19 MiB, hai lượt, một lane. Token truy cập JWT HS256 sống 15 phút, kiểm tra phiên trong PostgreSQL. Refresh token ngẫu nhiên, chỉ lưu SHA-256 digest, hạn phiên 7 ngày và thay digest bằng cập nhật có điều kiện. Cookie chỉ liên quan tuyến refresh/logout tương ứng, HttpOnly, SameSite=Lax và Secure trong production. Token truy cập nằm trong bộ nhớ của trang. Dùng HTTPS và triển khai UI/API cùng site để cookie hoạt động, liệt kê các origin chính xác. Trang quản trị có phạm vi token riêng, phân quyền từ PostgreSQL và audit cho đăng nhập, đăng xuất, truy cập dashboard.

Các lần kiểm tra database và Redis có giới hạn thời gian trả lời. Giá trị cache có TTL. Endpoint health phản hồi degraded khi một dịch vụ không sẵn sàng. Cấu hình tải và xác thực khi nạp module. Vite đóng gói client cho trình duyệt PC và mobile hiện đại, metadata phiên bản có trong lockfile. Không cần Docker.
