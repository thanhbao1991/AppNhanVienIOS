import Foundation

// Field name phải khớp tuyệt đối JSON backend trả về (không có CodingKeys riêng).

struct ApiEnvelope<T: Decodable>: Decodable {
    let isSuccess: Bool
    let message: String?
    let data: T?
    let warnings: [String]?
}

// ---- Auth ----

/// GET /api/nhan-vien-app/phien-ban — bản đang chạy < toiThieu thì app bị chặn tới khi cập nhật (PhienBanGate).
struct PhienBanNhanVienDto: Decodable { let toiThieu: Int?; let link: String?; let thongBao: String? }

struct LoginRequest: Encodable { let taiKhoan: String; let matKhau: String; let thietBi: String?; let nenTang: String?; let thietBiId: String? }
struct RefreshRequest: Encodable { let refreshToken: String; let thietBi: String?; let nenTang: String?; let thietBiId: String? }

struct LoginResponse: Decodable {
    let thanhCong: Bool?
    let message: String?
    let token: String?
    let tenHienThi: String?
    let vaiTro: String?
    let refreshToken: String?
}

// ---- Thông báo (chuông) — GET /api/ThongBaoNoiBo?chiDon=true: chỉ đơn mới/sửa/xoá ----

struct ThongBaoNoiBoDto: Decodable, Identifiable {
    let id: String
    let loai: String
    let noiDung: String
    let hoaDonId: String?
    let taoLuc: String
}

enum LoginResult {
    case success(LoginResponse)
    case rejected(String)
    case networkError
}

// Danh sách thiết bị đang đăng nhập (màn hình "Thiết bị đăng nhập") — giống trang Tài khoản Apple.

struct ChiTieuHangNgayDto: Decodable, Identifiable {
    let id: String
    let ten: String
    let soLuong: Double
    let donGia: Double
    let thanhTien: Double
    let ghiChu: String?
    let ngay: String?
    let ngayGio: String?
    let nguyenLieuId: String
    let billThang: Bool
    /// Tài khoản đã thêm dòng chi tiêu này — nil ở dữ liệu cũ trước khi có field.
    let tenTaiKhoan: String?
}

/// Đề xuất ngày mua tiếp theo của 1 nguyên liệu (GET /api/ChiTieuHangNgay/de-xuat-mua) — nguonAI=false

struct ChiTieuHangNgayCreateRequest: Encodable {
    let ten: String
    let soLuong: Double
    let donGia: Double
    let thanhTien: Double
    let ghiChu: String?
    let ngay: String
    let ngayGio: String
    let nguyenLieuId: String
    let billThang: Bool
}

// ---- Thêm chi tiêu từ ảnh hoá đơn (Gemini) ----

struct ReceiptParseLineDto: Decodable, Identifiable {
    var id: String { rawText }
    let rawText: String
    let soLuong: Double
    let donGia: Double
    let suggestedNguyenLieuId: String?
    let suggestedNguyenLieuTen: String?
    let suggestedFromLearnedAlias: Bool
}

struct ReceiptParseResultDto: Decodable {
    let lines: [ReceiptParseLineDto]
    let tongTrenPhieu: Double?
}

struct ChiTieuHangNgayBulkItemRequest: Encodable {
    let nguyenLieuId: String
    let ten: String?
    let soLuong: Double
    let donGia: Double
    let thanhTien: Double?
    let ghiChu: String?
    let billThang: Bool
    /// Có giá trị thì Backend tự học/ghi đè alias RawText → nguyenLieuId cho lần đọc ảnh sau —
    /// xem ChiTieuHangNgayBulkItemDto.RawText (Backend).
    let rawText: String?
}

struct ChiTieuHangNgayBulkCreateRequest: Encodable {
    let ngay: String
    let ngayGio: String?
    let billThang: Bool
    let items: [ChiTieuHangNgayBulkItemRequest]
}

struct NguyenLieuDto: Decodable, Identifiable {
    let id: String
    let ten: String
    let donViTinh: String?
    let giaNhap: Double
    var ngungSuDung: Bool
    let thuTu: Int
    /// Liên kết tồn kho bán hàng — màn "Cập nhật nguyên liệu" (NguyenLieuListView) KHÔNG cho sửa 2
    /// field này, chỉ đọc rồi gửi lại y nguyên khi Update, tránh vô tình xoá mất liên kết tồn kho
    /// (UpdateAsync bên Backend ghi đè toàn bộ field, thiếu 2 field này sẽ set về null/0).
    let nguyenLieuBanHangId: String?
    let heSoQuyDoiBanHang: Double?
    /// Mua qua Shopee (giỏ cam), ghim lên đầu màn Giá nguyên liệu — optional để không vỡ khi backend cũ chưa trả field.
    var muaShopee: Bool?
}

struct NguyenLieuCreateRequest: Encodable {
    let ten: String
}

struct SanPhamBienTheDto: Decodable, Identifiable, Hashable {
    let id: String
    let sanPhamId: String
    let tenBienThe: String
    let giaBan: Double
    let macDinh: Bool
}

struct SanPhamDto: Decodable, Identifiable {
    let id: String
    let ten: String
    let ngungBan: Bool
    let tenNhomSanPham: String?
    let thuTu: Int
    let bienThe: [SanPhamBienTheDto]
    /// Chuỗi token đã chuẩn hoá sẵn từ server (SanPhamSearchHelper.BuildTimKiem: tên không dấu +
    /// tên liền không cách + viết tắt tự nhận diện ("ts") + VietTat tự đặt tay ("cfk"...), nối bằng
    /// ";"). Dùng để tìm món khớp Desktop (SanPhamMatchHelper.Search) thay vì so trực tiếp `ten`.
    let timKiem: String?
    /// Ảnh menu cho AppDatHangIOS (app khách đặt hàng) — nil nếu chưa có ảnh khớp/upload.
    let hinhAnh: String?
    /// Ảnh NHỎ server tạo sẵn (rộng 320px) cho thumbnail/danh sách, ảnh GỐC nét cho chỗ xem to (19/11/2026, chủ quán:
    /// "chỗ nào hiển thị to thì dùng ảnh gốc, chỗ nào nhỏ thì ảnh nhỏ — không tải ảnh to rồi thu nhỏ"). Chỉ đọc từ server.
    var hinhAnhNho: String? = nil
    var hinhAnhGoc: String? = nil
    var anhNho: String? { hinhAnhNho ?? hinhAnh }
    var anhLon: String? { hinhAnhGoc ?? hinhAnh }
}

// ---- Thống kê ngày ----

struct NamedAmountDto: Decodable, Identifiable {
    let ten: String
    let soTien: Double
    /// Khoá gộp thật (ChiTieuItemDto.NguyenLieuId ở backend) — dùng để khớp lại đúng nhóm khi bấm
    /// xem chi tiết, KHÔNG so bằng `ten` (chữ tự do, có thể lệch hoa/thường giữa các lần nhập).
    var nguyenLieuId: String? = nil
    var id: String { ten }
}

struct DoanhThuItemDto: Decodable, Identifiable {
    let ten: String
    let doanhThu: Double
    var id: String { ten }
}

struct KhachTienDto: Decodable, Identifiable {
    let khachHangId: String?
    let tenKhachHang: String
    let soTien: Double
    var id: String { tenKhachHang }
}

struct CongNoItemDto: Decodable, Identifiable {
    let khachHangId: String?
    let hoaDonId: String?
    let ngayGio: String?
    let tenKhachHang: String
    let soTienNo: Double
    var id: String { hoaDonId ?? (khachHangId ?? tenKhachHang) }
}

struct DonChuaThanhToanItemDto: Decodable, Identifiable {
    let khachHangId: String?
    let hoaDonId: String?
    let tenKhachHang: String
    let soTien: Double
    var id: String { hoaDonId ?? (khachHangId ?? tenKhachHang) }
}


struct TongNoItemDto: Decodable, Identifiable {
    let khachHangId: String?
    let tenKhachHang: String
    let tongConLai: Double
    var id: String { khachHangId ?? tenKhachHang }
}


struct ThongKeChiTieuDto: Decodable {
    let chiTieuNgay: Double
    let danhSachChiTieuNgay: [NamedAmountDto]
    let chiTieuThang: Double
    let danhSachChiTieuThang: [NamedAmountDto]
}

struct ThongKeCongNoDto: Decodable {
    let tongCongNoNgay: Double
    let danhSachCongNoNgay: [CongNoItemDto]
}

struct ThongKeThanhToanDto: Decodable {
    let tongTienMat: Double
    let tongChuyenKhoan: Double
    /// Phần khách trả bằng Xu (ví) — không phải tiền thật, KHÔNG cộng vào tổng thẻ Thanh toán.
    /// Optional: backend cũ chưa trả trường này.
    let tongViXu: Double?
    /// Tiền thật khách nạp Xu qua chuyển khoản (không gắn hoá đơn) — CK + Nạp Xu = tiền vào ngân hàng.
    /// KHÔNG cộng vào tổng thẻ Thanh toán, không liên quan Kiểm tiền. Optional như trên.
    let tongNapXu: Double?
    /// Nạp Xu bằng TIỀN MẶT qua nhân viên lúc SePay dừng (mã NVTM-) — tiền nằm trong két nhưng không thuộc đơn nào.
    /// Hiện trong dòng "Nạp Xu" gộp (NapXuRow, bấm mở tiền mặt/chuyển khoản); KHÔNG cộng vào tổng thẻ, KHÔNG cộng vào Kiểm tiền (chủ quán 31/12/2026).
    var tongNapXuTienMat: Double? = nil
    /// Phần Xu quán tặng trong tongViXu (backend 05/12/2026) — dòng phụ "Xu nạp … · Xu tặng …" như AppQuanLy. nil = backend cũ.
    var tongViXuThuong: Double? = nil
    let danhSachTienMat: [NamedAmountDto]
}


struct ThongKeDoanhThuNgayDto: Decodable {
    let tongDoanhThu: Double
    let danhSach: [DoanhThuItemDto]
}

struct ThongKeTraNoNgayDto: Decodable {
    let tongTraNoTaiQuan: Double
    let tongTraNoShipper: Double
    let traNoTaiQuan: [KhachTienDto]
    let traNoShipper: [KhachTienDto]
}


struct ThongKeDonChuaThanhToanDto: Decodable {
    let tongChuaThanhToan: Double
    let danhSach: [DonChuaThanhToanItemDto]
}


struct TongNoDto: Decodable {
    let tongConLai: Double
    let danhSach: [TongNoItemDto]
}

/// 31/12/2026 thêm thẻ Giảm giá + Xu quán tặng cho giống AppQuanLyIOS (chủ quán "giống nhau đi, trừ ô to trên cùng").
/// Chỉ khai trường cần dùng — JSON thừa trường (danhSachDonQuan…) không sao.
struct GiamGiaItemDto: Decodable, Identifiable {
    let hoaDonId: String
    let tenKhachHang: String
    let soTien: Double
    var id: String { hoaDonId }
}

struct GiamGiaNhomDto: Decodable {
    let ten: String
    let tong: Double
    let danhSach: [GiamGiaItemDto]
}

struct ThongKeGiamGiaDto: Decodable {
    let tongGiamGia: Double
    let nhom: [GiamGiaNhomDto]?
}

struct ThongKeXuQuanTangDto: Decodable {
    let tong: Double
    let nhom: [GiamGiaNhomDto]
}


struct LuongShipperDto: Decodable {
    let doanhThuShip: Double
    let chiXang: Double
    let chiUng: Double
    /// Thưởng làm đủ tháng, không nghỉ ngày nào (28/12/2026) — máy chủ tính sẵn từ câu trả lời hằng ngày ở AppQuanLyIOS.
    let thuongDuThang: Double?
    /// Lý do ("Nghỉ 2 ngày (5/1, 12/1)"…); nil = tháng này không có dòng thưởng.
    let ghiChuDuThang: String?
    /// Các ngày nghỉ trong tháng ("2026-12-05T00:00:00"), máy chủ từ 30/12/2026; nil = máy chủ cũ / không có dòng thưởng.
    let ngayNghi: [String]?
    /// Từng khoản ứng trong tháng — đủ mọi dòng cộng vào chiUng, kể cả bill tháng và dòng chủ quán nhập (máy chủ từ 31/12/2026).
    let ungChiTiet: [ChiTieuHangNgayDto]?
    /// Số ngày từng ca của người làm linh động (từ tháng 1/2027); nil = tính lương như thường.
    let linhDong: LuongLinhDongDto?
}

struct ActionResult { let success: Bool; let message: String?; var warnings: [String] = [] }

// ---- Ship — GET /api/shipper/shipper (khớp Models.kt AppShipperAndroid) ----

struct ShipperHoaDonDto: Decodable, Identifiable {
    let id: String
    let tenKhachHangText: String?
    let diaChiText: String?
    let soDienThoaiText: String?
    let ghiChuShipper: String?
    let conLai: Double
    let tongNoKhachHang: Double?
    let thanhTien: Double
    let ngayNo: String?
    let ngayShip: String?
    let khachHangId: String?
    /// "Ship" | "AppDatHang" — nil ở backend cũ chưa trả field.
    let phanLoai: String?
    /// Đơn app khách chọn "Nhận tại quán" — vẫn bị gán NguoiShip=Nhã nhưng không phải đơn giao.
    let nhanTaiQuan: Bool?

    var tenHienThi: String { (tenKhachHangText?.isEmpty == false) ? tenKhachHangText! : "Khách lẻ" }
    var tongNo: Double { tongNoKhachHang ?? 0 }
}
