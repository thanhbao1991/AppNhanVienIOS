import SwiftUI

/// Tính lương NGƯỜI ĐANG ĐĂNG NHẬP (CauHinhTaiKhoan — admin không đi giao thì Nhã, 30/12/2026) — không lưu gì lên server,
/// chỉ đọc chi ứng của người đó trong tháng
/// (GET /api/ThongKe/luong-shipper-thang — kèm luôn từng khoản ứng từ 31/12/2026). Lương hiện tại là ô nhập tại chỗ để thử nhiều kịch bản.
/// Công thức: Còn nhận = Lương hiện tại + Thưởng chuyên cần − Ứng. Chủ quán 30/12/2026: chỉ 1 card, "Còn nhận" là dòng tổng
/// ở dưới cùng, không chữ giải thích; chạm Thưởng chuyên cần xem ngày nghỉ.
struct TinhLuongView: View {
    @Binding var isLoggedIn: Bool
    private let shipperTen = CauHinhTaiKhoan.tenShip

    @State private var currentDate = Date()
    @State private var luong: LuongShipperDto?
    @State private var hasLoaded = false
    /// Điền sẵn theo bảng trong app (CauHinhTaiKhoan.luongTheoTen — ⛔ không lấy từ máy chủ) — vẫn sửa tại chỗ được để thử, không lưu.
    @State private var luongHienTaiText = Self.formatThousands(String(Int(CauHinhTaiKhoan.luongMacDinh)))
    @State private var showUngDetail = false
    @State private var showNgayNghi = false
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
        .sheet(isPresented: $showUngDetail) {
            ChiTieuThangDetailSheet(ten: "Ứng \(shipperTen)", chuSoHuu: shipperTen, items: ungItems)
        }
        .sheet(isPresented: $showNgayNghi) {
            NgayNghiSheet(thang: Calendar.current.component(.month, from: currentDate),
                          ngayNghi: luong?.ngayNghi, ghiChu: luong?.ghiChuDuThang)
        }
    }

    /// 1 thẻ trắng (chủ quán 30/12/2026: chỉ 1 card, Còn nhận dưới cùng, không chữ giải thích) — 31/12/2026 theo kiểu thẻ
    /// AppQuanLy: mỗi dòng icon tròn đặc (lương / + thưởng / − ứng) + chữ đậm vừa + số tiền.
    private var theLuong: some View {
        VStack(spacing: 0) {
            dongLuong
            Divider().padding(.leading, 56)
            if luong?.ghiChuDuThang != nil {
                Button { showNgayNghi = true } label: {
                    dongBam("plus", "Thưởng chuyên cần", luong?.thuongDuThang ?? 0, .successColor)
                }
                .buttonStyle(.plain)
                Divider().padding(.leading, 56)
            }
            Button { showUngDetail = true } label: {
                dongBam("minus", "Đã ứng", luong?.chiUng ?? 0, .dangerColor)
            }
            .buttonStyle(.plain)
            Divider()
            dongConNhan
        }
        .background(TheNen())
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

    /// Dòng chạm được: icon tròn + chữ bên trái, số tiền + mũi tên bên phải.
    private func dongBam(_ icon: String, _ ten: String, _ tien: Double, _ mau: Color) -> some View {
        HStack(spacing: 12) {
            IconBadge(symbol: icon, color: mau, size: 32)
            Text(ten).font(.subheadline.weight(.medium)).foregroundColor(.primary)
            Spacer()
            MoneyText(value: tien, font: .subheadline.bold(), color: mau)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundColor(.textMuted.opacity(0.6))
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

/// Ngày nghỉ trong tháng (chạm dòng Thưởng chuyên cần) — máy chủ lấy từ câu trả lời hằng ngày ở AppQuanLyIOS.
private struct NgayNghiSheet: View {
    let thang: Int
    let ngayNghi: [String]?
    let ghiChu: String?

    @Environment(\.dismiss) private var dismiss

    private var ngays: [Date] { (ngayNghi ?? []).compactMap { HoaDonFormatting.parseIso($0) }.sorted() }

    var body: some View {
        NavigationStack {
            List {
                if ngayNghi == nil {
                    // Máy chủ chưa gửi danh sách ngày (bản cũ) — chỉ có câu tóm tắt.
                    Text(ghiChu ?? "").font(.subheadline).hangThe()
                } else if ngays.isEmpty {
                    EmptyStateView(symbol: "checkmark.seal", title: "Chưa nghỉ ngày nào").hangThe()
                } else {
                    Text("\(ngays.count) ngày nghỉ")
                        .font(.footnote.bold())
                        .foregroundColor(.textMuted)
                        .hangThe()
                    ForEach(ngays, id: \.self) { d in
                        HStack(spacing: 12) {
                            IconBadge(symbol: "moon.zzz.fill", color: .orange, size: 32)
                            Text(DateNavFormat.weekdayTitle.string(from: d).capitalizedFirst)
                                .font(.subheadline.weight(.medium))
                            Spacer()
                        }
                        .padding(12)
                        .background(TheNen(phu: Color.orange.opacity(0.08)))
                        .hangThe()
                    }
                }
            }
            .danhSachThe()
            .navigationTitle("Ngày nghỉ tháng \(thang)")
            .navigationBarTitleDisplayMode(.inline)
            .thanhTrenThuongHieu()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Xong") { dismiss() }.foregroundColor(.white) }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
