import SwiftUI

/// Tính lương NGƯỜI ĐANG ĐĂNG NHẬP (CauHinhTaiKhoan — admin không đi giao thì Nhã, 30/12/2026) — không lưu gì lên server,
/// chỉ đọc chi ứng của người đó trong tháng
/// (GET /api/ThongKe/luong-shipper-thang — kèm luôn từng khoản ứng từ 31/12/2026). Lương hiện tại là ô nhập tại chỗ để thử nhiều kịch bản.
/// Công thức: Còn nhận = Lương hiện tại + Thưởng chuyên cần − Ứng. Chủ quán 30/12/2026: chỉ 1 card, "Còn nhận" là dòng tổng
/// ở dưới cùng, không chữ giải thích; chạm Thưởng chuyên cần xem ngày nghỉ. 31/12/2026: chạm Đã ứng / Thưởng thì MỞ CHI TIẾT
/// NGAY TRONG THẺ (kiểu StatCard), không mở màn mới ("mở ra chi tiết chứ đừng mở màn mới").
/// Người làm linh động (Hân, từ tháng 1/2027): máy chủ gửi `linhDong` → 2 dòng Làm full / Làm đến 6h thay dòng Lương hiện tại.
struct TinhLuongView: View {
    @Binding var isLoggedIn: Bool
    private let shipperTen = CauHinhTaiKhoan.tenShip

    @State private var currentDate = Date()
    @State private var luong: LuongShipperDto?
    @State private var hasLoaded = false
    /// Điền sẵn theo bảng nhét lúc build (BangLuong — ⛔ không lấy từ máy chủ) — vẫn sửa tại chỗ được để thử, không lưu.
    @State private var luongHienTaiText = CauHinhTaiKhoan.luongMacDinh.map { Self.formatThousands(String(Int($0))) } ?? ""
    @State private var moUng = false
    @State private var moThuong = false
    @FocusState private var luongFocused: Bool

    /// Máy chủ gửi kèm lương (31/12/2026). Trước đó lọc từ /ChiTieuHangNgay/month — API đó giấu dòng chủ quán nhập với nhân
    /// viên → Hân thấy "Đã ứng 1.800.000đ" mà danh sách trống (cả khoản 574k bill tháng 25/11 của Nhã cũng mất).
    private var ungItems: [ChiTieuHangNgayDto] { luong?.ungChiTiet ?? [] }

    /// nil = chưa có mức lương → báo rõ, không tính bằng 0.
    private var luongHienTai: Double? { Double(luongHienTaiText.filter(\.isNumber)) }

    /// Gõ tới đâu format dấu chấm ngăn cách tới đó (kiểu "10.000.000").
    private static func formatThousands(_ raw: String) -> String {
        let digits = raw.filter(\.isNumber)
        guard let value = Int(digits) else { return "" }
        return HoaDonFormatting.moneyFormatter.string(from: NSNumber(value: value)) ?? digits
    }

    private var mucLinhDong: MucLuongLinhDong? { BangLuong.cua(shipperTen)?.linhDong }

    private func tinhKetQua(_ luong: LuongShipperDto) -> Double? {
        let thuong = luong.thuongDuThang ?? 0
        if let d = luong.linhDong { return mucLinhDong?.ketQua(d, thuong: thuong, ung: luong.chiUng) }
        guard let luongHienTai else { return nil }
        return luongHienTai + thuong - luong.chiUng
    }

    private var ketQua: Double? { luong.flatMap(tinhKetQua) }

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
            if let d = luong?.linhDong { khoiLinhDong(d) } else { dongLuong }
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

    /// Tiền từng ca — y hệt 2 dòng ở Tính lương AppQuanLyIOS.
    @ViewBuilder
    private func khoiLinhDong(_ d: LuongLinhDongDto) -> some View {
        let muc = mucLinhDong
        dongCa("sun.max.fill", "Làm full", muc.map { MucLuongLinhDong.cachTinh(d.soNgayFull, $0.full, d) } ?? "\(d.soNgayFull) ngày", muc?.tienFull(d).rounded())
        Divider().padding(.leading, 56)
        dongCa("sunset.fill", "Làm đến 6h", muc.map { MucLuongLinhDong.cachTinh(d.soNgayDen6h, $0.den6h, d) } ?? "\(d.soNgayDen6h) ngày", muc?.tienDen6h(d).rounded())
        if let nhac = MucLuongLinhDong.nhacChuaRoCa(d) {
            Text(nhac)
                .font(.caption)
                .foregroundColor(.dangerColor)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 56)
                .padding(.bottom, 12)
        }
    }

    private func dongCa(_ icon: String, _ ten: String, _ cachTinh: String, _ tien: Double?) -> some View {
        HStack(spacing: 12) {
            IconBadge(symbol: icon, color: .brandPrimary, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(ten).font(.subheadline.weight(.medium))
                Text(cachTinh).font(.caption).foregroundColor(.textMuted)
            }
            Spacer()
            if let tien { MoneyText(value: tien, font: .subheadline.bold()) }
        }
        .padding(12)
    }

    private var dongLuong: some View {
        HStack(spacing: 12) {
            IconBadge(symbol: "banknote", color: .brandPrimary, size: 32)
            Text("Lương hiện tại").font(.subheadline.weight(.medium))
            TextField("Nhập số", text: $luongHienTaiText)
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
            } else if luong != nil {
                Text(BangLuong.chuaCo).font(.subheadline.weight(.semibold)).foregroundColor(.dangerColor)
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
