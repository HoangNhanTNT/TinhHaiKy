# PostgreSQL và Prisma

Mô hình thật nằm trong `database/schema.prisma`. Migration SQL khởi tạo trong `database/migrations`. Tất cả khóa chính là UUID, với `createdAt` và `updatedAt`. Quan hệ Auth, Profile, Admin RBAC được lưu trong PostgreSQL.

| Bảng                                  | Vai trò                                                                                      |
| ------------------------------------- | -------------------------------------------------------------------------------------------- |
| User, Account                         | Danh tính người chơi, email duy nhất và tài khoản đi kèm                                     |
| PlayerProfile, GameServer             | Mỗi tài khoản có tối đa một hồ sơ trên mỗi máy chủ                                           |
| RefreshToken                          | Một hàng cho mỗi phiên và digest duy nhất. Check constraint bắt buộc đúng một loại chủ phiên |
| AdminUser, AdminRole, AdminPermission | Danh tính riêng và liên kết nhiều vai trò/quyền                                              |
| AuditLog                              | Hành động quản trị và thời gian, liên kết admin nếu còn tồn tại                              |
| GameConfigVersion                     | Snapshot JSON duy nhất theo phiên bản                                                        |

`pnpm db:migrate` áp các migration đã lưu. `pnpm db:seed` tạo máy chủ phát triển, snapshot cấu hình và tài khoản admin khi có cả hai biến seed. Chạy lại seed không đặt lại mật khẩu admin. Tạo schema kiểm thử riêng bằng `TEST_DATABASE_URL` trước khi chạy tích hợp.

Phase tiếp theo sẽ thêm MainCharacter và HeroInstance liên kết PlayerProfile, cấu hình Job/Skill/Item/Stage theo ID bền vững, Equipment liên kết HeroInstance và Item, Formation theo PlayerProfile, BattleSession, AFKSession và SummonHistory theo PlayerProfile. Chỉ tạo bảng khi luồng nghiệp vụ tương ứng được triển khai.
