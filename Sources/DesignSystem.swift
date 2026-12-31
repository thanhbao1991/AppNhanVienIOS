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

/// Tròn đặc màu + SF Symbol trắng — Y HỆT IconBadge AppQuanLyIOS (AppIcon.swift). 31/12/2026 chủ quán: "app nhân viên xấu,
/// xem appquanly mà học theo" → mọi thành phần dưới đây chép theo AppQuanLy.
struct IconBadge: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(color))
    }
}

/// Như IconBadge nhưng là chữ cái đầu (người nhập khoản ứng…).
struct ChuCaiTron: View {
    let ten: String
    let color: Color
    var size: CGFloat = 36

    var body: some View {
        Text(String(ten.prefix(1)).uppercased())
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundColor(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(color))
    }
}

/// Nền thẻ ở các tab: trắng bo 18 có bóng nhẹ, tuỳ chọn phủ màu nhạt theo loại — Y HỆT TheNen AppQuanLyIOS
/// (HoaDonFormatting.swift). Dùng trong `.background(TheNen(...))`.
struct TheNen: View {
    var phu: Color? = nil
    var vien: Color? = nil

    var body: some View {
        RoundedRectangle(cornerRadius: Brand.bo, style: .continuous)
            .fill(Color.white)
            .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
            .overlay {
                if let phu { RoundedRectangle(cornerRadius: Brand.bo, style: .continuous).fill(phu) }
            }
            .overlay {
                if let vien { RoundedRectangle(cornerRadius: Brand.bo, style: .continuous).strokeBorder(vien, lineWidth: 1.5) }
            }
    }
}

extension View {
    /// 1 dòng List(.plain) thành 1 thẻ riêng trên nền xám — cách AppQuanLy xếp thẻ đơn/chi tiêu (List .plain, hàng trong suốt,
    /// không vạch kẻ, cách nhau 8).
    func hangThe() -> some View {
        self
            .listRowInsets(EdgeInsets(top: 4, leading: 14, bottom: 4, trailing: 14))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    /// List .plain trên nền xám của app — đi cùng hangThe().
    func danhSachThe() -> some View {
        self
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.appNen)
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

/// Dòng nhãn — số tiền trong thẻ — Y HỆT AmountRow AppQuanLyIOS (ThongKeView.swift): chữ đậm vừa, dòng phụ xám nhỏ.
struct AmountRow: View {
    let label: String
    var sub: String? = nil
    let value: Double
    var color: Color = .primary

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.subheadline.weight(.medium))
                if let sub {
                    Text(sub).font(.caption).foregroundColor(.textMuted)
                }
            }
            Spacer()
            MoneyText(value: value, font: .subheadline.weight(.semibold), color: color)
        }
        .padding(.vertical, 2)
    }
}

/// Dòng "Nạp Xu" trong thẻ Thanh toán — Y HỆT NapXuRow AppQuanLyIOS (chủ quán 31/12/2026): một dòng tổng, bấm vào mới mở
/// "Nạp Xu tiền mặt" (nhân viên nhận lúc SePay dừng — tiền nằm trong két) và "Nạp Xu chuyển khoản". Tổng = 0 thì ẩn.
struct NapXuRow: View {
    let tienMat: Double
    let chuyenKhoan: Double
    @State private var moRong = false

    var body: some View {
        if tienMat + chuyenKhoan > 0 {
            VStack(spacing: 4) {
                Button { withAnimation(.easeInOut(duration: 0.2)) { moRong.toggle() } } label: {
                    HStack(spacing: 6) {
                        Text("Nạp Xu").font(.subheadline.weight(.medium)).foregroundColor(.primary)
                        Image(systemName: "chevron.down")
                            .font(.caption2.bold())
                            .foregroundColor(.textMuted)
                            .rotationEffect(.degrees(moRong ? 180 : 0))
                        Spacer()
                        MoneyText(value: tienMat + chuyenKhoan, font: .subheadline.weight(.semibold), color: .primary)
                    }
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if moRong {
                    dongCon("Nạp Xu tiền mặt", tienMat)
                    dongCon("Nạp Xu chuyển khoản", chuyenKhoan)
                }
            }
        }
    }

    private func dongCon(_ ten: String, _ soTien: Double) -> some View {
        HStack {
            Text(ten).font(.footnote).foregroundColor(.textMuted)
            Spacer()
            MoneyText(value: soTien, font: .footnote.weight(.semibold), color: .textMuted)
        }
        .padding(.leading, 14)
    }
}

/// Hàng tổng phụ trong thẻ (vd "Chi ngày", "Tại quán") — chữ nhỏ đậm xám, đứng trước các dòng con — như SubTotalRow AppQuanLy.
struct SubTotalRow: View {
    let label: String
    let value: Double
    var color: Color = .primary

    var body: some View {
        HStack {
            Text(label).font(.footnote.weight(.bold)).foregroundColor(.textMuted)
            Spacer()
            MoneyText(value: value, font: .footnote.weight(.bold), color: color)
        }
        .padding(.top, 4)
    }
}

/// Thẻ thống kê bấm mở rộng tại chỗ — Y HỆT StatCard AppQuanLyIOS: tròn nhạt + icon màu, tên, số tiền màu mục, mũi tên xoay.
struct StatCard<Content: View>: View {
    let icon: String
    let title: String
    let value: Double
    var color: Color = .brandPrimary
    let content: Content
    @State private var expanded = false

    /// Init rõ ràng — struct có @State private nên không trông vào init tự sinh khi gọi từ file khác.
    /// `moSan`: thẻ mở sẵn khi vào màn (Thanh toán — chủ quán 31/12/2026: luôn thấy Kiểm tiền), vẫn chạm để đóng được.
    init(icon: String, title: String, value: Double, color: Color = .brandPrimary, moSan: Bool = false, @ViewBuilder content: () -> Content) {
        self.icon = icon
        self.title = title
        self.value = value
        self.color = color
        self.content = content()
        self._expanded = State(initialValue: moSan)
    }

    var body: some View {
        VStack(spacing: 0) {
            Button { withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() } } label: { dauThe }
                .buttonStyle(.plain)
            if expanded {
                Divider().padding(.horizontal, 12)
                VStack(spacing: 4) { content }
                    .padding(12)
            }
        }
        .background(TheNen(phu: color.opacity(0.06)))
    }

    private var dauThe: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(color)
                .frame(width: 30, height: 30)
                .background(Circle().fill(color.opacity(0.15)))
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
            Spacer()
            MoneyText(value: value, font: .subheadline.bold(), color: color)
            Image(systemName: "chevron.down")
                .font(.caption2.bold())
                .foregroundColor(.textMuted)
                .rotationEffect(.degrees(expanded ? 180 : 0))
        }
        .padding(12)
        .contentShape(Rectangle())
    }
}

/// Viên nhãn trạng thái nền đặc chữ trắng (Tiền mặt / Chuyển khoản / #tháng…) — như nhãn trên thẻ đơn AppQuanLy.
struct NhanTrangThai: View {
    let text: String
    let color: Color
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol).font(.caption2) }
            Text(text).font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.6)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 8).padding(.vertical, 2)
        .background(Capsule().fill(color))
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

/// Băng báo lỗi tải, có nút Thử lại — Y HỆT ThongKeLoadErrorBanner AppQuanLy (nền vàng nhạt bo 10).
struct LoadErrorRow: View {
    var text = "Chưa tải được dữ liệu"
    let onRetry: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.warningColor)
            Text(text).font(.footnote.weight(.medium))
            Spacer()
            Button("Thử lại", action: onRetry).font(.footnote.bold())
        }
        .padding(10)
        .background(Color.warningColor.opacity(0.15))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// Ô tìm kiếm trắng bo 14 có bóng nhẹ, viền màu khi đang gõ — Y HỆT SearchFieldRow AppQuanLyIOS (SearchBar.swift).
struct SearchFieldRow: View {
    @Binding var text: String
    var placeholder: String = "Tìm..."
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13))
                .foregroundColor(isFocused ? .brandPrimary : .textMuted)
            TextField(placeholder, text: $text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .focused($isFocused)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.textMuted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isFocused ? Color.brandPrimary : Color.clear, lineWidth: 1.5)
        )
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

// MARK: - Thanh trên + thanh đáy của tab (tự vẽ, như AppQuanLyIOS)

/// Chiều cao chung mọi thanh trên/đáy — Y HỆT HeaderBarMetrics/FooterBarMetrics AppQuanLy (DateNav.swift): chuyển tab nội dung
/// không nhảy vị trí.
enum HeaderBarMetrics {
    static let rowHeight: CGFloat = 38
    static let verticalPadding: CGFloat = 10
}

enum FooterBarMetrics {
    static let minHeight: CGFloat = HeaderBarMetrics.rowHeight + HeaderBarMetrics.verticalPadding * 2
}

/// Thanh trên TỰ VẼ của mỗi tab (31/12/2026, thay thanh điều hướng hệ thống) — như DaySearchBar/DayDateBar(tinted:) AppQuanLy:
/// nền gradient tràn lên tai thỏ, chữ/nút trắng. Trái: tài khoản; giữa: chọn ngày/tháng; phải: nút riêng của tab + chuông.
/// Tab đặt trong NavigationStack KHÔNG tiêu đề, không toolbar (thanh hệ thống tự ẩn) — giống AppQuanLy.
struct ThanhTrenTab<Giua: View, Phai: View>: View {
    @Binding var isLoggedIn: Bool
    let giua: Giua
    let phai: Phai

    init(isLoggedIn: Binding<Bool>, @ViewBuilder giua: () -> Giua, @ViewBuilder phai: () -> Phai) {
        _isLoggedIn = isLoggedIn
        self.giua = giua()
        self.phai = phai()
    }

    var body: some View {
        ZStack {
            giua
            HStack(spacing: 14) {
                AccountMenu(isLoggedIn: $isLoggedIn)
                Spacer(minLength: 0)
                phai.foregroundColor(.white)
                ThongBaoButton()
            }
        }
        .frame(height: HeaderBarMetrics.rowHeight)
        .padding(.horizontal)
        .padding(.vertical, HeaderBarMetrics.verticalPadding)
        .background(Brand.gradient.ignoresSafeArea(edges: .top))
    }
}

extension View {
    /// Thanh điều hướng hệ thống gradient (kiểu cũ) — CHỈ còn màn Ảnh menu (tab đã ẩn từ 19/11/2026); 4 tab chính dùng ThanhTrenTab.
    func staffToolbar(isLoggedIn: Binding<Bool>) -> some View {
        toolbar {
            ToolbarItem(placement: .navigationBarLeading) { AccountMenu(isLoggedIn: isLoggedIn) }
            ToolbarItem(placement: .navigationBarTrailing) { ThongBaoButton() }
        }
        .thanhTrenThuongHieu()
    }
}

extension ThanhTrenTab where Phai == EmptyView {
    init(isLoggedIn: Binding<Bool>, @ViewBuilder giua: () -> Giua) {
        self.init(isLoggedIn: isLoggedIn, giua: giua, phai: { EmptyView() })
    }
}

extension String {
    /// "thứ hai, 02/11" → "Thứ hai, 02/11" (DateFormatter vi_VN viết thường chữ đầu).
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
