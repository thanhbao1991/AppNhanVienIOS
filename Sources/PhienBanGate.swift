import SwiftUI
import UIKit

/// Bắt cập nhật (chủ quán 30/12/2026): mỗi lần mở app hỏi máy chủ mức tối thiểu (chủ quán bật ở AppQuanLyIOS › Tài khoản).
/// Bản đang chạy thấp hơn → màn chặn che hết app, chỉ còn nút mở TestFlight. Mức lưu máy → mất mạng vẫn chặn, khỏi lách.
@MainActor
final class PhienBanGate: ObservableObject {
    static let shared = PhienBanGate()

    private static let keyToiThieu = "phienBan.toiThieu"
    private static let keyLink = "phienBan.link"
    private static let keyThongBao = "phienBan.thongBao"

    /// CFBundleVersion: bản TestFlight = số lần chạy CI. Bản sideload của CI = giờ build 14 chữ số → không bao giờ bị chặn.
    nonisolated static let banHienTaiChuoi: String = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
    nonisolated static var banHienTai: Int? { Int(banHienTaiChuoi) }

    @Published private(set) var toiThieu: Int?
    @Published private(set) var link: String
    @Published private(set) var thongBao: String

    var biChan: Bool {
        guard let toiThieu, let ban = Self.banHienTai else { return false }
        return ban < toiThieu
    }

    private init() {
        let d = UserDefaults.standard
        toiThieu = d.object(forKey: Self.keyToiThieu) as? Int
        link = d.string(forKey: Self.keyLink) ?? "itms-beta://"
        thongBao = d.string(forKey: Self.keyThongBao)
            ?? "Đã có bản mới của app Nhân viên. Mở TestFlight, bấm Cập nhật rồi mở lại app."
    }

    func kiem() async {
        guard !RuntimeEnv.isRunningUnitTests, Prefs.isLoggedIn,
              let dto = await APIClient.shared.getPhienBan() else { return }
        toiThieu = dto.toiThieu
        if let l = dto.link, !l.isEmpty { link = l }
        if let t = dto.thongBao, !t.isEmpty { thongBao = t }
        let d = UserDefaults.standard
        d.set(toiThieu, forKey: Self.keyToiThieu)
        d.set(link, forKey: Self.keyLink)
        d.set(thongBao, forKey: Self.keyThongBao)
    }
}

struct PhienBanChanView: View {
    @ObservedObject var gate: PhienBanGate
    @State private var dangKiem = false

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "arrow.down.app.fill")
                .font(.system(size: 64))
                .foregroundColor(.brandPrimary)
            Text("Cần cập nhật app")
                .font(.title2.weight(.bold))
            Text(gate.thongBao)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal, 32)
            if let ban = PhienBanGate.banHienTai, let toiThieu = gate.toiThieu {
                Text("Bản đang dùng: \(ban) · cần từ bản \(toiThieu)")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            Button {
                if let url = URL(string: gate.link) { UIApplication.shared.open(url) }
            } label: {
                Text(gate.link.hasPrefix("itms-beta") ? "Mở TestFlight để cập nhật" : "Mở App Store để cập nhật")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.brandPrimary, in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 32)
            .padding(.top, 8)
            Button {
                Task {
                    dangKiem = true
                    await gate.kiem()
                    dangKiem = false
                }
            } label: {
                if dangKiem { ProgressView() } else { Text("Kiểm tra lại").font(.subheadline.weight(.semibold)) }
            }
            .disabled(dangKiem)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appNen.ignoresSafeArea())
    }
}
