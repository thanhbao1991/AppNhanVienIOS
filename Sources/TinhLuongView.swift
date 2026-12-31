import SwiftUI

/// Tính lương NGƯỜI ĐANG ĐĂNG NHẬP (CauHinhTaiKhoan — admin không đi giao thì Nhã, 30/12/2026) — không lưu gì lên server,
/// chỉ đọc chi ứng của người đó trong tháng
/// (GET /api/ThongKe/luong-shipper-thang — kèm luôn từng khoản ứng từ 31/12/2026). Lương hiện tại là ô nhập tại chỗ để thử nhiều kịch bản.
/// Công thức: Còn nhận = Lương hiện tại + Thưởng chuyên cần − Ứng. Chủ quán 30/12/2026: chỉ 1 card, "Còn nhận" là dòng tổng
/// ở dưới cùng, không chữ giải thích; chạm Thưởng chuyên cần xem ngày nghỉ. 31/12/2026: chạm Đã ứng / Thưởng thì MỞ CHI TIẾT
/// NGAY TRONG THẺ (kiểu StatCard), không mở màn mới ("mở ra chi tiết chứ đừng mở màn mới").
struct TinhLuongView: View {
    @Binding var isLoggedIn: Bool
    private let shipperTen = CauHinhTaiKhoan.tenShip

    @State private var currentDate = Date()
    @State private var luong: LuongShipperDto?
    @State private var hasLoaded = false
    /// Điền sẵn theo bảng trong app (CauHinhTaiKhoan.luongTheoTen — ⛔ không lấy từ máy chủ) — vẫn sửa tại chỗ được để thử, không lưu.
    @State private var luongHienTaiText = Self.formatThousands(String(Int(CauHinhTaiKhoan.luongMacDinh)))
    @State private var moUng = false
    @State private var moThuong = false
    @FocusState private var luongFocused: Bool

    /// Máy chủ gửi kèm lương (31/12/2026). Trước đó lọc từ /ChiTieuHangNgay/month — API đó giấu dòng chủ quán nhập với nhân
    /// viên → Hân thấy "Đã ứng 1.800.000đ" mà danh sách trống (cả khoản 574k bill tháng 25/11 của Nhã cũng mất).
    private var ungItems: [ChiTieuHangNgayDto] { luong?.ungChiTiet ?? [] }

    private var luongHienTai: Double { Double(luongHienTaiText.filter(\.isNumber)) ?? 0 }

    /// Gõ tới đâu format dấu chấm ngăn cách tới đó (kiểu "10.000.000").
    private static func formatThousands(_ raw: String) -> String {
        let digits = raw.filter(\.isNumber)
        guard let value = Int(digits) else { return "" }
        return HoaDonFormatting.moneyFormatter.string(from: NSNumber(value: value)) ?? digits
    }

    private func tinhKetQua(_ luong: LuongShipperDto) -> Double { luongHienTai + (luong.thuongDuThang ?? 0) - luong.chiUng }

    private var ketQua: Double? { luong.map(tinhKetQua) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ThanhTrenTab(isLoggedIn: $isLoggedIn) {
                    MonthStepperBar(date: $currentDate) { Task { await load() } }
                }
                if !hasLoaded {
                    fullScreenLoading()
                } else {
                    ScrollView {
                        theLuong
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                    }
                    .background(Color.appNen)
                    .scrollDismissesKeyboard(.interactively)
                    .refreshable { await load() }
                }
            }
            .background(Color.appNen)
            // Thanh trên tự vẽ (ThanhTrenTab) thay thanh hệ thống; chỉ giữ nút "Xong" trên bàn phím.
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Xong") { luongFocused = false }
                }
            }
        }
        .task { await load() }
    }

    /// 1 thẻ trắng (chủ quán 30/12/2026: chỉ 1 card, Còn nhận dưới cùng, không chữ giải thích) — 31/12/2026 theo kiểu thẻ
    /// AppQuanLy: mỗi dòng icon tròn đặc (lương / + thưởng / − ứng) + chữ đậm vừa + số tiền.
    private var theLuong: some View {
        VStack(spacing: 0) {
            dongLuong
            Divider().padding(.leading, 56)
            if luong?.ghiChuDuThang != nil {
                khoiThuong
                Divider().padding(.leading, 56)
            }
            khoiUng
            Divider()
            dongConNhan
        }
        .background(TheNen())
    }

    /// Dòng Thưởng chuyên cần + danh sách ngày nghỉ mở tại chỗ. Tách riêng cho máy build Intel của CI type-check nhanh.
    @ViewBuilder
    private var khoiThuong: some View {
        Button { withAnimation(.easeInOut(duration: 0.2)) { moThuong.toggle() } } label: {
            dongBam("plus", "Thưởng chuyên cần", luong?.thuongDuThang ?? 0, .successColor, mo: moThuong)
        }
        .buttonStyle(.plain)
        if moThuong {
            DanhSachNgayNghi(ngayNghi: luong?.ngayNghi, ghiChu: luong?.ghiChuDuThang)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
        }
    }

    /// Dòng Đã ứng + từng khoản ứng mở tại chỗ.
    @ViewBuilder
    private var khoiUng: some View {
        Button { withAnimation(.easeInOut(duration: 0.2)) { moUng.toggle() } } label: {
            dongBam("minus", "Đã ứng", luong?.chiUng ?? 0, .dangerColor, mo: moUng)
        }
        .buttonStyle(.plain)
        if moUng {
            DanhSachUng(chuSoHuu: shipperTen, items: ungItems)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
        }
    }

    private var dongLuong: some View {
        HStack(spacing: 12) {
            IconBadge(symbol: "banknote", color: .brandPrimary, size: 32)
            Text("Lương hiện tại").font(.subheadline.weight(.medium))
            TextField("10.000.000", text: $luongHienTaiText)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .font(.subheadline.bold())
                .monospacedDigit()
                .focused($luongFocused)
                .onChange(of: luongHienTaiText) { newValue in
                    let formatted = Self.formatThousands(newValue)
                    if formatted != newValue { luongHienTaiText = formatted }
                }
            Text("đ").font(.subheadline).foregroundColor(.textMuted)
        }
        .padding(12)
    }

    /// Dòng chạm được: icon tròn + chữ bên trái, số tiền + mũi tên xuống (xoay lên khi đang mở) bên phải.
    private func dongBam(_ icon: String, _ ten: String, _ tien: Double, _ mau: Color, mo: Bool) -> some View {
        HStack(spacing: 12) {
            IconBadge(symbol: icon, color: mau, size: 32)
            Text(ten).font(.subheadline.weight(.medium)).foregroundColor(.primary)
            Spacer()
            MoneyText(value: tien, font: .subheadline.bold(), color: mau)
            Image(systemName: "chevron.down")
                .font(.caption.weight(.semibold))
                .foregroundColor(.textMuted.opacity(0.6))
                .rotationEffect(.degrees(mo ? 180 : 0))
        }
        .padding(12)
        .contentShape(Rectangle())
    }

    private var dongConNhan: some View {
        HStack {
            Text("Còn nhận").font(.headline)
            Spacer()
            if let ketQua {
                MoneyText(value: ketQua, font: .system(size: 26, weight: .bold, design: .rounded),
                          color: ketQua >= 0 ? .successColor : .dangerColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .padding(14)
    }

    private func load() async {
        let cal = Calendar.current
        // Server chỉ giữ tiền ứng tháng này + tháng trước — chọn tháng cũ hơn thì về tháng trước (chủ quán 02/12/2026:
        // thiếu tiền ứng thì không cho xem để khỏi sai).
        if let moc = cal.date(byAdding: .month, value: -1, to: Date()),
           cal.compare(currentDate, to: moc, toGranularity: .month) == .orderedAscending {
            currentDate = moc
        }
        let thang = cal.component(.month, from: currentDate)
        let nam = cal.component(.year, from: currentDate)

        luong = await APIClient.shared.getLuongShipperThang(ten: shipperTen, thang: thang, nam: nam)
        hasLoaded = true
    }
}
