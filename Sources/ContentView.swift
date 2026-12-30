import SwiftUI

/// App nhân viên có 4 tab (theo thứ tự): Thống kê (theo ngày), Ship, Chi tiêu, Lương (tab Ảnh menu đã ẩn 19/11/2026).
/// Tab nào hiện + Ship/Lương của ai do máy chủ quyết theo người đăng nhập (CauHinhTaiKhoan, 30/12/2026 — Hân chỉ Ship + Lương).
/// Chưa đăng nhập → LoginView; refresh token bị thu hồi (APIClient bắn .sessionExpired) → tự quay về LoginView.
struct ContentView: View {
    @State private var isLoggedIn = Prefs.isLoggedIn
    @ObservedObject private var thongBao = ThongBaoBadge.shared
    @ObservedObject private var dipLe = DipLe.shared
    /// Bắt cập nhật (30/12/2026) — bản cũ hơn mức chủ quán đặt thì che hết app.
    @ObservedObject private var phienBan = PhienBanGate.shared
    @ObservedObject private var cauHinh = CauHinhTaiKhoan.shared
    @Environment(\.scenePhase) private var scenePhase
    /// Màn chào dịp lễ (chỉ lúc mở app) — xem DipLe.swift, cùng cách AppQuanLyIOS.
    /// Có dịp lưu máy → hiện ngay từ khung hình đầu (không chờ server).
    @State private var manChao: DipLeTheme? = DipLe.themeLuuMay()
    /// Tab đang chọn (nil = tab đầu tiên được hiện) + các tab đã mở ít nhất 1 lần (giữ nguyên trạng thái khi qua lại, như TabView).
    @State private var tabChon: TabNhanVien?
    @State private var daMo: Set<TabNhanVien> = []

    private var cacTab: [TabNhanVien] { TabNhanVien.allCases.filter { !cauHinh.an($0) } }
    private var tabHien: TabNhanVien? {
        if let t = tabChon, cacTab.contains(t) { return t }
        return cacTab.first
    }

    var body: some View {
        ZStack {
            Group {
                if isLoggedIn && !cauHinh.daCo {
                    ChoCauHinhView(cauHinh: cauHinh)
                } else if isLoggedIn {
                    // Thanh tab TỰ VẼ như AppQuanLyIOS MainTabView (31/12/2026, chủ quán "xem appquanly mà học theo") thay
                    // TabView hệ thống. Ẩn tab "Ảnh menu" (user 19/11/2026): chỉ đổi ảnh menu qua màn duyệt ảnh ở tab Kê AppQuanLyIOS.
                    khungTab
                    // Đổi tài khoản / máy chủ đổi tab → dựng lại hết (Ship/Lương đọc tên người lúc tạo).
                    .id(cauHinh.dto)
                    // Phiên cũ còn hiệu lực lúc mở app, hoặc vừa đăng nhập xong → xin quyền + đăng ký push.
                    .onAppear { PushNotifications.requestAndRegister() }
                    .sheet(isPresented: $thongBao.moChuong) { ThongBaoListView() }
                } else {
                    LoginView(isLoggedIn: $isLoggedIn)
                }
            }
            .tint(.brandPrimary)
            // Đổi dịp lễ (màu chủ đạo) → dựng lại toàn bộ để mọi màn ăn màu mới (Color.brandPrimary là static).
            .id(dipLe.phienBan)
            if isLoggedIn && phienBan.biChan {
                PhienBanChanView(gate: phienBan)
                    .zIndex(20)
            }
            if let theme = manChao {
                DipLeManChaoView(theme: theme, tieuDe: dipLe.tieuDe, moTa: dipLe.moTa) { manChao = nil }
                    .zIndex(10)
            }
        }
        .task { await phienBan.kiem() }
        .task { await cauHinh.tai() }
        .onChange(of: isLoggedIn) { daVao in
            tabChon = nil
            daMo = []
            if daVao {
                Task { await phienBan.kiem() }
                Task { await cauHinh.tai() }
            }
        }
        .task {
            // Đã có dịp lưu máy thì màn chào đang hiện sẵn — chỉ tải lại ngầm. Chưa có thì chỉ hiện nếu server trả
            // kịp ~1s; chậm hơn thì bỏ lần này, khỏi bật màn chào đè lúc đang dùng app.
            let daHienSan = manChao != nil
            let batDau = Date()
            await dipLe.load()
            if !daHienSan, Date().timeIntervalSince(batDau) < 1.0, let t = dipLe.active { manChao = t }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                Task { await dipLe.load() }
                Task { await phienBan.kiem() }
                Task { await cauHinh.tai() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .sessionExpired)) { _ in
            isLoggedIn = false
        }
    }
}

extension ContentView {
    /// Nội dung tab (chỉ dựng tab đã mở, giữ trạng thái khi qua lại) + thanh tab đáy. Tách khỏi body: máy build Intel của CI type-check
    /// chậm (xem ShipView.body).
    fileprivate var khungTab: some View {
        VStack(spacing: 0) {
            ZStack {
                ForEach(cacTab, id: \.self) { tab in
                    if daMo.contains(tab) || tab == tabHien {
                        manTab(tab)
                            .opacity(tab == tabHien ? 1 : 0)
                            .allowsHitTesting(tab == tabHien)
                            .accessibilityHidden(tab != tabHien)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if cacTab.count > 1, let hien = tabHien {
                Divider()
                ThanhTab(cacTab: cacTab, chon: hien) { tab in
                    tabChon = tab
                    daMo.insert(tab)
                }
            }
        }
        .onAppear { if let t = tabHien { daMo.insert(t) } }
    }

    @ViewBuilder
    fileprivate func manTab(_ tab: TabNhanVien) -> some View {
        switch tab {
        case .thongKe: ThongKeView(isLoggedIn: $isLoggedIn)
        case .ship: ShipView(isLoggedIn: $isLoggedIn)
        case .chiTieu: ChiTieuListView(isLoggedIn: $isLoggedIn)
        case .luong: TinhLuongView(isLoggedIn: $isLoggedIn)
        }
    }
}

extension TabNhanVien {
    var ten: String {
        switch self {
        case .thongKe: return "Thống kê"
        case .ship: return "Ship"
        case .chiTieu: return "Chi tiêu"
        case .luong: return "Lương"
        }
    }

    /// Icon thường / lúc đang chọn (bản .fill nếu SF Symbols có — "bicycle" không có bản .fill).
    var icon: String {
        switch self {
        case .thongKe: return "chart.pie"
        case .ship: return "bicycle"
        case .chiTieu: return "cart"
        case .luong: return "banknote"
        }
    }

    var iconChon: String { self == .ship ? icon : icon + ".fill" }
}

/// Thanh tab đáy — Y HỆT tabBar AppQuanLyIOS MainTabView: icon 20 (đặc khi chọn) + chữ 10, màu thương hiệu / xám, nền .bar.
private struct ThanhTab: View {
    let cacTab: [TabNhanVien]
    let chon: TabNhanVien
    let onChon: (TabNhanVien) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(cacTab, id: \.self) { tab in
                Button { onChon(tab) } label: {
                    VStack(spacing: 3) {
                        Image(systemName: chon == tab ? tab.iconChon : tab.icon)
                            .font(.system(size: 20))
                            .frame(width: 26, height: 22)
                        Text(tab.ten)
                            .font(.system(size: 10, weight: .medium))
                    }
                    .foregroundColor(chon == tab ? .brandPrimary : .textMuted)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chon == tab ? .isSelected : [])
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 4)
        .background(.bar)
    }
}
