import Foundation

// Bắn khi APIClient phát hiện refresh token bị thu hồi/hết hạn thật (không tự cứu được nữa) —
// ContentView lắng nghe để đưa app quay lại LoginView thay vì để request lỗi âm thầm.
extension Notification.Name {
    static let sessionExpired = Notification.Name("sessionExpired")
}

/// Host app THẬT được khởi động khi chạy unit test (bundle test được "inject" vào app để
/// @testable import hoạt động) — nghĩa là mọi .task/logic UI bình thường (vd LoginView tự
/// doLogin() bằng tài khoản hardcode) vẫn chạy thật, âm thầm bắn network + ghi đè Prefs bất kỳ
/// lúc nào trong lúc test đang chạy, không đồng bộ với setUp/tearDown của bài test nào cả — đã
/// từng gây APIClientRefreshTests fail ngẫu nhiên vì token lạ ("t1" từ 1 test khác) lọt vào Prefs
/// giữa chừng lúc bài test này đang assert. Dùng cờ này để tắt hẳn các hành vi tự động đó khi
/// chạy dưới XCTest.
enum RuntimeEnv {
    static let isRunningUnitTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
}

enum Prefs {
    static let apiBase = "https://api.denncoffee.com"
    private static let defaults = UserDefaults.standard
    private static let keyToken = "token"
    private static let keyRefreshToken = "refresh_token"
    private static let keyDisplayName = "display_name"
    private static let keyLastTaiKhoan = "last_tai_khoan"
    private static let keyManualLogout = "manual_logout"
    private static let keyCauHinh = "cau_hinh_tai_khoan"

    static var token: String? {
        get { defaults.string(forKey: keyToken) }
        set { defaults.set(newValue, forKey: keyToken) }
    }
    static var refreshToken: String? {
        get { defaults.string(forKey: keyRefreshToken) }
        set { defaults.set(newValue, forKey: keyRefreshToken) }
    }
    static var displayName: String? {
        get { defaults.string(forKey: keyDisplayName) }
        set { defaults.set(newValue, forKey: keyDisplayName) }
    }
    static var isLoggedIn: Bool { !(token?.isEmpty ?? true) }

    /// Tài khoản đăng nhập gần nhất, để tự điền lại khi hiện form thủ công (sau đăng xuất).
    static var lastTaiKhoan: String {
        get { defaults.string(forKey: keyLastTaiKhoan) ?? "" }
        set { defaults.set(newValue, forKey: keyLastTaiKhoan) }
    }

    /// True khi user vừa bấm "Đăng xuất" chủ động — LoginView phải đứng yên chờ bấm tay, không
    /// tự auto-login lại ngay. Reset về false ngay khi login (tự động hoặc thủ công) thành công.
    static var manualLogout: Bool {
        get { defaults.bool(forKey: keyManualLogout) }
        set { defaults.set(newValue, forKey: keyManualLogout) }
    }

    /// Mốc (19 ký tự "yyyy-MM-ddTHH:mm:ss") thông báo mới nhất đã xem trên MÁY NÀY — xem ThongBaoBadge.
    static var thongBaoDaXemDen: String {
        get { defaults.string(forKey: "thong_bao_da_xem_den") ?? "" }
        set { defaults.set(newValue, forKey: "thong_bao_da_xem_den") }
    }

    static func saveSession(token: String, refreshToken: String?, displayName: String?) {
        Prefs.token = token
        if let rt = refreshToken, !rt.isEmpty { Prefs.refreshToken = rt }
        if let dn = displayName, !dn.isEmpty { Prefs.displayName = dn }
        manualLogout = false
    }

    static func clear() {
        token = nil
        refreshToken = nil
        displayName = nil
        cauHinh = nil
    }

    /// Cài đặt app của người đang đăng nhập (tab ẩn, tên ship, lương điền sẵn) — xem CauHinhTaiKhoan.
    static var cauHinh: CauHinhNhanVienDto? {
        get { defaults.data(forKey: keyCauHinh).flatMap { try? JSONDecoder().decode(CauHinhNhanVienDto.self, from: $0) } }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: keyCauHinh)
            } else {
                defaults.removeObject(forKey: keyCauHinh)
            }
        }
    }
}
