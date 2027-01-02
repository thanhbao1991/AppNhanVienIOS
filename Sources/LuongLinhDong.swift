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

    /// "12 ngày full · 5 ngày đến 6h", ca 0 ngày thì bỏ; nil = chưa có ngày nào.
    var moTaNgay: String? {
        var phan: [String] = []
        if soNgayFull > 0 { phan.append("\(soNgayFull) ngày full") }
        if soNgayDen6h > 0 { phan.append("\(soNgayDen6h) ngày đến 6h") }
        return phan.isEmpty ? nil : phan.joined(separator: " · ")
    }

    /// nil = đủ ca, không cần nhắc.
    var nhacChonCa: String? { soNgayChuaRoCa > 0 ? "\(soNgayChuaRoCa) ngày chưa chọn ca" : nil }
}

struct CachTinhCa: Hashable {
    let ten: String
    let soNgay: Int
    let muc: Double
    let soNgayThang: Int
    let tien: Double
    /// "Full: 12 × <mức tháng> ÷ 31"
    var chu: String { "\(ten): \(soNgay) × \(HoaDonFormatting.money(muc)) ÷ \(soNgayThang)" }
}

/// Mức lương một THÁNG nếu làm cả tháng cùng một ca.
struct MucLuongLinhDong: Hashable {
    var full: Double
    var den6h: Double

    private func phanFull(_ d: LuongLinhDongDto) -> Double { full * Double(d.soNgayFull) / Double(max(d.soNgayThang, 1)) }
    private func phanDen6h(_ d: LuongLinhDongDto) -> Double { den6h * Double(d.soNgayDen6h) / Double(max(d.soNgayThang, 1)) }

    /// Số ở dòng "Lương": cộng hai ca trước rồi mới làm tròn đến đồng.
    func luong(_ d: LuongLinhDongDto) -> Double { (phanFull(d) + phanDen6h(d)).rounded() }

    func conNhan(_ d: LuongLinhDongDto, thuong: Double, ung: Double) -> Double { luong(d) + thuong - ung }

    /// Cách tính từng ca (chạm dòng Lương mới hiện), ca 0 ngày thì bỏ. Lẻ 1đ do làm tròn dồn vào dòng dưới để cộng lại đúng số Lương.
    func cachTinh(_ d: LuongLinhDongDto) -> [CachTinhCa] {
        let tienFull = phanFull(d).rounded()
        var dong: [CachTinhCa] = []
        if d.soNgayFull > 0 { dong.append(CachTinhCa(ten: "Full", soNgay: d.soNgayFull, muc: full, soNgayThang: d.soNgayThang, tien: tienFull)) }
        if d.soNgayDen6h > 0 { dong.append(CachTinhCa(ten: "Đến 6h", soNgay: d.soNgayDen6h, muc: den6h, soNgayThang: d.soNgayThang, tien: luong(d) - tienFull)) }
        return dong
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
