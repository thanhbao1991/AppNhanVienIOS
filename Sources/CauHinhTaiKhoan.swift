import SwiftUI

/// Cài đặt app theo NGƯỜI ĐĂNG NHẬP — GET /api/nhan-vien-app/cau-hinh (chủ quán 30/12/2026, lúc cho Hân vào app: Hân không
/// thấy Thống kê/Chi tiêu, tab Ship chỉ đơn Hân đi, lương điền sẵn 7tr). Trước đó app viết cứng "Nhã".
/// Đổi tab/lương của ai: sửa CauHinhApps "NhanVienApp.TaiKhoan" trên máy chủ, không phải ra bản app.
struct CauHinhNhanVienDto: Codable, Hashable {
    /// Tên lọc đơn tab Ship + tính lương. nil = tài khoản không đi giao (admin) → giữ cách cũ (Nhã).
    let tenShip: String?
    /// Mục "Ứng (Tên)" của người này — tab Lương lọc tiền ứng theo mục này.
    let ungNguyenLieuId: String?
    /// "ThongKe" | "Ship" | "ChiTieu" | "Luong".
    let anTab: [String]?
    let luongMacDinh: Double?
}

enum TabNhanVien: String {
    case thongKe = "ThongKe", ship = "Ship", chiTieu = "ChiTieu", luong = "Luong"
}

/// Lưu máy (Prefs.cauHinh) → mở app hiện đúng tab ngay, mất mạng vẫn giữ. Đổi người đăng nhập/đăng xuất thì bỏ.
/// Chưa có bản lưu máy (lần đầu đăng nhập / vừa cập nhật app) → ContentView chờ tải xong mới hiện tab, kẻo lộ tab bị ẩn.
@MainActor
final class CauHinhTaiKhoan: ObservableObject {
    static let shared = CauHinhTaiKhoan()

    // Tài khoản không đi giao (admin) — máy chủ không gửi tên ship → xem đơn/lương của Nhã như trước 30/12/2026.
    nonisolated static let tenShipCu = "Nhã"
    /// "Ứng (Nhã)" — như backend (TaiKhoans.UngNguyenLieuId của ty). KHÔNG lọc theo Ten (chữ gõ tay mỗi dòng).
    nonisolated static let ungNguyenLieuIdCu = "7995B334-44D1-4768-89C7-280E6B0413AE"
    nonisolated static let luongMacDinhChung: Double = 10_000_000

    @Published private(set) var dto: CauHinhNhanVienDto? = Prefs.cauHinh
    @Published private(set) var loiTai = false

    var daCo: Bool { dto != nil || RuntimeEnv.isRunningUnitTests }

    func an(_ tab: TabNhanVien) -> Bool { dto?.anTab?.contains(tab.rawValue) ?? false }

    func tai() async {
        guard !RuntimeEnv.isRunningUnitTests, Prefs.isLoggedIn else { return }
        loiTai = false
        if let moi = await APIClient.shared.getCauHinh() {
            guard Prefs.isLoggedIn else { return } // đăng xuất trong lúc chờ
            Prefs.cauHinh = moi
            if moi != dto { dto = moi }
        } else if dto == nil {
            loiTai = true
        }
    }

    /// Đổi người đăng nhập — bỏ cài đặt của người trước (Prefs.clear() cũng xoá bản lưu máy).
    func xoa() {
        dto = nil
        loiTai = false
        Prefs.cauHinh = nil
    }

    // Đọc thẳng bản lưu máy — dùng được cả ở giá trị mặc định của @State.
    nonisolated static var tenShip: String {
        let ten = Prefs.cauHinh?.tenShip?.trimmingCharacters(in: .whitespaces) ?? ""
        return ten.isEmpty ? tenShipCu : ten
    }

    nonisolated static var ungNguyenLieuId: String? {
        guard let ch = Prefs.cauHinh, let ten = ch.tenShip, !ten.isEmpty else { return ungNguyenLieuIdCu }
        return ch.ungNguyenLieuId
    }

    nonisolated static var luongMacDinh: Double {
        guard let l = Prefs.cauHinh?.luongMacDinh, l > 0 else { return luongMacDinhChung }
        return l
    }
}

/// Chờ tải cài đặt tài khoản lần đầu (chưa có bản lưu máy).
struct ChoCauHinhView: View {
    @ObservedObject var cauHinh: CauHinhTaiKhoan

    var body: some View {
        if cauHinh.loiTai {
            VStack(spacing: 16) {
                EmptyStateView(symbol: "wifi.exclamationmark", title: "Chưa tải được tài khoản",
                               message: "Kiểm tra mạng rồi thử lại.")
                Button("Thử lại") { Task { await cauHinh.tai() } }
                    .buttonStyle(.gradientProminent)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.appNen.ignoresSafeArea())
        } else {
            fullScreenLoading()
        }
    }
}
