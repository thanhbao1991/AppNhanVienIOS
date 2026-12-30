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

    var body: some View {
        ZStack {
            Group {
                if isLoggedIn && !cauHinh.daCo {
                    ChoCauHinhView(cauHinh: cauHinh)
                } else if isLoggedIn {
                    TabView {
                        if !cauHinh.an(.thongKe) {
                            ThongKeView(isLoggedIn: $isLoggedIn)
                                .tabItem { Label("Thống kê", systemImage: "chart.bar.xaxis") }
                        }
                        if !cauHinh.an(.ship) {
                            ShipView(isLoggedIn: $isLoggedIn)
                                .tabItem { Label("Ship", systemImage: "bicycle") }
                        }
                        if !cauHinh.an(.chiTieu) {
                            ChiTieuListView(isLoggedIn: $isLoggedIn)
                                .tabItem { Label("Chi tiêu", systemImage: "cart") }
                        }
                        if !cauHinh.an(.luong) {
                            TinhLuongView(isLoggedIn: $isLoggedIn)
                                .tabItem { Label("Lương", systemImage: "banknote") }
                        }
                        // Ẩn tab "Ảnh menu" (user 19/11/2026): chỉ đổi ảnh menu qua màn duyệt ảnh ở tab Kê AppQuanLyIOS.
                    }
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
