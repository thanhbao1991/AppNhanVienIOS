import SwiftUI
import UIKit

// Thành phần giao diện dùng chung mọi tab. 09/11/2026: theo style app khách (AppDatHangIOS Theme.swift +
// TaiKhoanUI.swift) — thanh trên gradient chéo màu chủ đạo → tối, chữ trắng; nền xám #F5F5F5; thẻ trắng
// bo 18 có bóng nhẹ; ô icon tô màu nhạt; nút chính gradient.

extension Color {
    /// Nền xám trung tính — cùng Theme.bg của app khách.
    static let appNen = Color(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF5 / 255)
    /// Bản tối của màu chủ đạo (navy #1E4E8C → ~#15375F, khớp primaryDark app khách) — tính theo màu hiện tại
    /// để dịp lễ đổi màu thì gradient đổi theo.
    static var brandPrimaryDark: Color { brandPrimary.toiHon(0.7) }

    func toiHon(_ heSo: CGFloat) -> Color {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return Color(red: r * heSo, green: g * heSo, blue: b * heSo)
    }
}

enum Brand {
    static let bo: CGFloat = 18
    /// Gradient chéo sáng→tối — thanh trên, nút chính, thanh lọc (cùng công thức Theme.primaryGradient app khách).
    static var gradient: LinearGradient {
        LinearGradient(colors: [.brandPrimary, .brandPrimaryDark], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

extension View {
    /// Thanh trên gradient chữ trắng — gắn vào nội dung gốc của mỗi NavigationStack (tab + sheet).
    /// Nút trên thanh phải tự tô trắng (.foregroundColor(.white)) vì app đặt .tint(.brandPrimary) toàn cục.
    func thanhTrenThuongHieu() -> some View {
        self
            .toolbarBackground(Brand.gradient, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
    }

    /// List/ScrollView trên nền xám #F5F5F5 (thay systemGroupedBackground).
    func nenApp() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Color.appNen)
    }

    /// 1 dòng List(.plain) thành 1 thẻ trắng riêng (cùng cardRow + cardBoxStyle app khách).
    func dongThe(dem: CGFloat = 12) -> some View {
        self
            .theTrang(dem: dem)
            .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    /// Thẻ trắng bo 18 có bóng nhẹ — khối cơ bản (cùng tkThe app khách).
    func theTrang(dem: CGFloat = 16) -> some View {
        self
            .padding(dem)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Brand.bo, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
            )
    }
}

/// Nút chính nền gradient (thay .borderedProminent) — cùng GradientProminentButtonStyle app khách.
struct GradientProminentButtonStyle: ButtonStyle {
    var danger = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(danger
                ? LinearGradient(colors: [.red, .red.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing)
                : Brand.gradient)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.45)
    }
}

extension ButtonStyle where Self == GradientProminentButtonStyle {
    static var gradientProminent: GradientProminentButtonStyle { GradientProminentButtonStyle() }
}

/// Ô vuông bo góc tô màu nhạt + SF Symbol cùng màu — kiểu TKIcon app khách (trước: nền đặc chữ trắng kiểu Cài đặt).
struct IconBadge: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 30

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.48, weight: .semibold))
            .foregroundColor(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
    }
}

/// Số tiền canh phải, chữ số đều nhau (không nhảy khi đổi số).
struct MoneyText: View {
    let value: Double
    var font: Font = .body
    var color: Color = .primary

    var body: some View {
        Text(HoaDonFormatting.money(value))
            .font(font)
            .foregroundColor(color)
            .monospacedDigit()
    }
}

/// Dòng nhãn — số tiền trong danh sách chi tiết.
struct AmountRow: View {
    let label: String
    let value: Double
    var color: Color = .primary
    var bold = false

    var body: some View {
        HStack {
            Text(label)
                .font(bold ? .subheadline.weight(.semibold) : .subheadline)
                .foregroundColor(bold ? .primary : .secondary)
            Spacer()
            MoneyText(value: value, font: bold ? .subheadline.weight(.semibold) : .subheadline, color: color)
        }
    }
}

/// Màn trống giữa danh sách (iOS 16 chưa có ContentUnavailableView).
struct EmptyStateView: View {
    let symbol: String
    let title: String
    var message: String? = nil

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 40, weight: .light))
                .foregroundColor(.secondary.opacity(0.6))
            Text(title).font(.headline)
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }
}

/// Dòng báo lỗi tải trong List, có nút Thử lại.
struct LoadErrorRow: View {
    var text = "Chưa tải được dữ liệu"
    let onRetry: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "wifi.exclamationmark").foregroundColor(.orange)
            Text(text).font(.subheadline)
            Spacer()
            Button("Thử lại", action: onRetry).font(.subheadline.weight(.semibold))
        }
    }
}

func fullScreenLoading() -> some View {
    ProgressView()
        .controlSize(.large)
        .tint(.brandPrimary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appNen)
}

// MARK: - Chọn ngày / tháng

/// Thanh giữa: 2 nút "Hôm qua" | "Hôm nay" — nhân viên chỉ được xem 2 ngày này
/// (chủ quán 30/12/2026: bỏ lịch chọn ngày tuỳ ý).
struct DateStepperBar: View {
    @Binding var date: Date
    var onChange: () -> Void

    private var cal: Calendar { Calendar.current }

    var body: some View {
        HaiNutKy(
            truoc: ("Hôm qua", cal.isDateInYesterday(date)),
            nay: ("Hôm nay", cal.isDateInToday(date)),
            chonTruoc: { chon(cal.date(byAdding: .day, value: -1, to: Date()) ?? Date()) },
            chonNay: { chon(Date()) }
        )
        .onAppear {
            // Ngày cũ còn giữ từ trước (vd mở app qua đêm) → về hôm nay.
            if !cal.isDateInToday(date) && !cal.isDateInYesterday(date) { chon(Date()) }
        }
    }

    private func chon(_ d: Date) {
        date = d
        onChange()
    }
}

/// Như DateStepperBar nhưng theo tháng: "Tháng trước" | "Tháng này" (chủ quán 30/12/2026: bỏ bánh xe chọn tháng/năm).
struct MonthStepperBar: View {
    @Binding var date: Date
    var onChange: () -> Void

    private var cal: Calendar { Calendar.current }
    private var thangTruoc: Date { cal.date(byAdding: .month, value: -1, to: Date()) ?? Date() }
    private var laThangNay: Bool { cal.isDate(date, equalTo: Date(), toGranularity: .month) }
    private var laThangTruoc: Bool { cal.isDate(date, equalTo: thangTruoc, toGranularity: .month) }

    var body: some View {
        HaiNutKy(
            truoc: ("Tháng trước", laThangTruoc),
            nay: ("Tháng này", laThangNay),
            chonTruoc: { chon(thangTruoc) },
            chonNay: { chon(Date()) }
        )
        .onAppear {
            if !laThangNay && !laThangTruoc { chon(Date()) }
        }
    }

    private func chon(_ d: Date) {
        date = d
        onChange()
    }
}

/// 2 nút liền trong viên trắng mờ giữa thanh trên; nút đang chọn nền trắng chữ màu thương hiệu.
private struct HaiNutKy: View {
    let truoc: (String, Bool)
    let nay: (String, Bool)
    let chonTruoc: () -> Void
    let chonNay: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            nut(truoc.0, chon: truoc.1, action: chonTruoc)
            nut(nay.0, chon: nay.1, action: chonNay)
        }
        .padding(3)
        .background(Color.white.opacity(0.18), in: Capsule())
    }

    private func nut(_ text: String, chon: Bool, action: @escaping () -> Void) -> some View {
        Button {
            if !chon { action() }
        } label: {
            Text(text)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .foregroundColor(chon ? .brandPrimary : .white)
                .padding(.horizontal, 14)
                .padding(.vertical, 5)
                .background(chon ? Color.white : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.15), value: chon)
    }
}

// MARK: - Thanh công cụ chung

extension View {
    /// Góc trái: tài khoản (tên + đăng xuất). Góc phải: chuông + nút riêng của tab (nếu có).
    func staffToolbar<Extra: View>(isLoggedIn: Binding<Bool>, @ViewBuilder extra: () -> Extra) -> some View {
        let extraView = extra()
        return toolbar {
            ToolbarItem(placement: .navigationBarLeading) { AccountMenu(isLoggedIn: isLoggedIn).foregroundColor(.white) }
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                ThongBaoButton().foregroundColor(.white)
                extraView.foregroundColor(.white)
            }
        }
        .thanhTrenThuongHieu()
    }

    func staffToolbar(isLoggedIn: Binding<Bool>) -> some View {
        staffToolbar(isLoggedIn: isLoggedIn) { EmptyView() }
    }
}

extension String {
    /// "thứ hai, 02/11" → "Thứ hai, 02/11" (DateFormatter vi_VN viết thường chữ đầu).
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
