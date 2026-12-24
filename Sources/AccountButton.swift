import SwiftUI

/// Menu tài khoản góc trái mọi tab — tên đang đăng nhập + Đăng xuất (có xác nhận, tránh chạm nhầm).
struct AccountMenu: View {
    @Binding var isLoggedIn: Bool
    @State private var showConfirm = false

    var body: some View {
        Menu {
            Section(Prefs.displayName ?? "Tài khoản") {
                Button(role: .destructive) { showConfirm = true } label: {
                    Label("Đăng xuất", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
        } label: {
            Image(systemName: "person.crop.circle")
                .font(.system(size: 20))
                .foregroundColor(.white)   // thanh trên gradient
                .accessibilityLabel("Tài khoản")
        }
        .confirmationDialog("Đăng xuất khỏi máy này?", isPresented: $showConfirm, titleVisibility: .visible) {
            Button("Đăng xuất", role: .destructive) {
                Task {
                    // Gỡ token trước khi xoá phiên — không thì máy đã đăng xuất vẫn nhận push đơn.
                    _ = await APIClient.shared.registerApnsDeviceToken(nil)
                    Prefs.clear()
                    Prefs.manualLogout = true
                    isLoggedIn = false
                }
            }
            Button("Huỷ", role: .cancel) {}
        }
    }
}
