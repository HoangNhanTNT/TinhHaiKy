# Kiến trúc

```mermaid
flowchart LR
    Game[Phaser game client]
    Admin[React admin panel]
    API[NestJS modular monolith]
    Worker[Worker process]
    DB[(PostgreSQL)]
    Redis[(Redis)]
    Game -->|REST v1 and Socket.IO| API
    Admin -->|REST v1| API
    API -->|Accounts sessions permissions config| DB
    API -->|Cache and health| Redis
    Worker -->|Connection foundation| Redis
```

| Nơi      | Trách nhiệm                                                                                          |
| -------- | ---------------------------------------------------------------------------------------------------- |
| Game     | Boot → Preload → Login → Main Menu → Game World. Gửi yêu cầu và hiển thị trạng thái do API cung cấp. |
| Admin    | Đăng nhập riêng. Hiển thị sức khỏe hệ thống và hồ sơ, lấy quyền từ API.                              |
| API      | Xác thực, profile, quản trị, WebSocket, health, kiểm tra môi trường.                                 |
| Worker   | Kết nối và vòng đời tiến trình riêng, nền cho công việc bất đồng bộ.                                 |
| Packages | Kiểu dữ liệu, Zod, danh mục cấu hình, hằng số và tiện ích chung.                                     |
| Database | Nguồn dữ liệu lâu dài. Redis hỗ trợ cache, không giữ tiến trình người chơi.                          |

Ranh giới Auth xử lý vòng đời phiên. Users và Players chỉ đọc danh tính đã xác thực. Admin kiểm tra vai trò/quyền từ cơ sở dữ liệu. WebSocket dùng JWT người chơi, chỉ mở heartbeat trong Phase 0. Client và admin chạy, build và deploy độc lập khỏi NestJS.
