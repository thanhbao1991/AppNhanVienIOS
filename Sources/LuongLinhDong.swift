import Foundation

/// Lương theo ca của người làm linh động (chủ quán 03/01/2027: Hân ngày làm full, ngày làm đến 6h tối; từ tháng 1/2027).
/// Máy chủ chỉ gửi SỐ NGÀY từng ca (⛔ không đưa mức lương lên máy chủ, chủ quán 31/12/2026); mức lương lấy từ BangLuong bên dưới.
/// File này Y HỆT ở AppQuanLyIOS và AppNhanVienIOS để hai app ra cùng số — sửa một bên là sửa cả bên kia.
struct LuongLinhDongDto: Decodable, Hashable {
    /// Số ngày thật của tháng (28–31).
    let soNgayThang: Int
    let soNgayFull: Int
    let soNgayDen6h: Int
    /// Ngày nghỉ không tính tiền.
    let soNgayNghi: Int
    /// Ngày đã qua mà chưa trả lời ca — chưa tính tiền.
    let soNgayChuaRoCa: Int
}

/// Mức lương một THÁNG nếu làm cả tháng cùng một ca.
struct MucLuongLinhDong: Hashable {
    var full: Double
    var den6h: Double

    func tienFull(_ d: LuongLinhDongDto) -> Double { full * Double(d.soNgayFull) / Double(max(d.soNgayThang, 1)) }
    func tienDen6h(_ d: LuongLinhDongDto) -> Double { den6h * Double(d.soNgayDen6h) / Double(max(d.soNgayThang, 1)) }

    /// Cộng trước rồi mới làm tròn đến đồng.
    func ketQua(_ d: LuongLinhDongDto, thuong: Double, ung: Double) -> Double {
        (tienFull(d) + tienDen6h(d) + thuong - ung).rounded()
    }

    /// "12 ngày × <mức tháng> ÷ 31"
    static func cachTinh(_ soNgay: Int, _ muc: Double, _ d: LuongLinhDongDto) -> String {
        "\(soNgay) ngày × \(HoaDonFormatting.money(muc)) ÷ \(d.soNgayThang)"
    }

    /// nil = đủ ca, không cần nhắc.
    static func nhacChuaRoCa(_ d: LuongLinhDongDto) -> String? {
        d.soNgayChuaRoCa > 0 ? "Còn \(d.soNgayChuaRoCa) ngày chưa rõ ca, chưa tính tiền" : nil
    }
}

/// Mức lương từng người. ⛔ KHÔNG viết số thật vào code: repo này công khai trên GitHub (03/01/2027). Số nằm ở GitHub Secret
/// `BANG_LUONG`, build-ios.yml nhét vào Info.plist (khoá `BangLuong`) CHỈ ở bản TestFlight — bản .ipa chưa ký là artifact ai cũng
/// tải được. Secret = base64 của JSON {"<tên>": {"luong", "full", "den6h"}, "*": {"luong"}}; "*" = người không có tên riêng.
/// Đổi lương: sửa secret ở CẢ HAI repo rồi ra bản app. Không đọc được → nil, màn hình báo "Chưa có mức lương", không ra số đoán.
struct BangLuong: Decodable, Hashable {
    /// Lương tháng cố định.
    let luong: Double?
    /// Lương tháng theo ca của người làm linh động.
    let full: Double?
    let den6h: Double?

    static let chuaCo = "Chưa có mức lương"
    static let hienTai = doc(Bundle.main.object(forInfoDictionaryKey: "BangLuong") as? String)

    static func doc(_ base64: String?) -> [String: BangLuong] {
        guard let base64, let data = Data(base64Encoded: base64, options: .ignoreUnknownCharacters) else { return [:] }
        return (try? JSONDecoder().decode([String: BangLuong].self, from: data)) ?? [:]
    }

    static func cua(_ ten: String, trong bang: [String: BangLuong] = hienTai) -> BangLuong? { bang[ten] ?? bang["*"] }

    var linhDong: MucLuongLinhDong? {
        guard let full, let den6h else { return nil }
        return MucLuongLinhDong(full: full, den6h: den6h)
    }
}
