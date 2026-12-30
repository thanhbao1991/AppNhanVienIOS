import SwiftUI

/// Tính lương Nhã — không lưu gì lên server, chỉ đọc chi ứng của Nhã trong tháng
/// (GET /api/ThongKe/luong-shipper-thang). Lương hiện tại là ô nhập tại chỗ để thử nhiều kịch bản.
/// Công thức: Còn nhận = Lương hiện tại + Thưởng chuyên cần − Ứng. Chủ quán 30/12/2026: chỉ 1 card, "Còn nhận" là dòng tổng
/// ở dưới cùng, không chữ giải thích; chạm Thưởng chuyên cần xem ngày nghỉ.
struct TinhLuongView: View {
    @Binding var isLoggedIn: Bool
    private let shipperTen = "Nhã"

    @State private var currentDate = Date()
    @State private var luong: LuongShipperDto?
    @State private var chiTieuMonthItems: [ChiTieuHangNgayDto] = []
    @State private var hasLoaded = false
    @State private var luongHienTaiText = Self.formatThousands("10000000")
    @State private var showUngDetail = false
    @State private var showNgayNghi = false
    @FocusState private var luongFocused: Bool

    /// NguyenLieuId cố định "Ứng (Nhã)" như backend (ThongKeService.UngNguyenLieuId) — KHÔNG lọc theo Ten.
    private static let ungNguyenLieuId = "7995B334-44D1-4768-89C7-280E6B0413AE"

    private var ungItems: [ChiTieuHangNgayDto] {
        chiTieuMonthItems.filter { $0.nguyenLieuId.caseInsensitiveCompare(Self.ungNguyenLieuId) == .orderedSame }
    }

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
            Group {
                if !hasLoaded {
                    fullScreenLoading()
                } else {
                    Form {
                        Section {
                            HStack {
                                Text("Lương hiện tại")
                                TextField("10.000.000", text: $luongHienTaiText)
                                    .keyboardType(.numberPad)
                                    .multilineTextAlignment(.trailing)
                                    .font(.body.weight(.semibold))
                                    .monospacedDigit()
                                    .focused($luongFocused)
                                    .onChange(of: luongHienTaiText) { newValue in
                                        let formatted = Self.formatThousands(newValue)
                                        if formatted != newValue { luongHienTaiText = formatted }
                                    }
                                Text("đ").foregroundColor(.secondary)
                            }
                            if luong?.ghiChuDuThang != nil {
                                Button { showNgayNghi = true } label: {
                                    dongBam("Thưởng chuyên cần", luong?.thuongDuThang ?? 0, .successColor)
                                }
                            }
                            Button { showUngDetail = true } label: {
                                dongBam("Đã ứng", luong?.chiUng ?? 0, .dangerColor)
                            }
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
                            .padding(.vertical, 6)
                        }
                    }
                    .nenApp()
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            // Ngày nằm giữa thanh trên (giữa tài khoản và chuông) — tiết kiệm chỗ (chủ quán 2026-11-08).
            .toolbar { ToolbarItem(placement: .principal) { MonthStepperBar(date: $currentDate) { Task { await load() } } } }
            .navigationBarTitleDisplayMode(.inline)
            .staffToolbar(isLoggedIn: $isLoggedIn)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Xong") { luongFocused = false }
                }
            }
        }
        .task { await load() }
        .sheet(isPresented: $showUngDetail) {
            ChiTieuThangDetailSheet(ten: "Ứng \(shipperTen)", items: ungItems)
        }
        .sheet(isPresented: $showNgayNghi) {
            NgayNghiSheet(thang: Calendar.current.component(.month, from: currentDate),
                          ngayNghi: luong?.ngayNghi, ghiChu: luong?.ghiChuDuThang)
        }
    }

    /// Dòng chạm được: chữ bên trái, số tiền + mũi tên bên phải.
    private func dongBam(_ ten: String, _ tien: Double, _ mau: Color) -> some View {
        HStack {
            Text(ten).foregroundColor(.primary)
            Spacer()
            MoneyText(value: tien, color: mau)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundColor(.secondary.opacity(0.5))
        }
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

        async let a = APIClient.shared.getLuongShipperThang(ten: shipperTen, thang: thang, nam: nam)
        async let b = APIClient.shared.getChiTieuByMonth(year: nam, month: thang)
        (luong, chiTieuMonthItems) = await (a, b)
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
                    Text(ghiChu ?? "")
                } else if ngays.isEmpty {
                    EmptyStateView(symbol: "checkmark.seal", title: "Chưa nghỉ ngày nào")
                } else {
                    Section("\(ngays.count) ngày") {
                        ForEach(ngays, id: \.self) { d in
                            Text(DateNavFormat.weekdayTitle.string(from: d).capitalizedFirst)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .nenApp()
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
