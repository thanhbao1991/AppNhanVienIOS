import SwiftUI

/// Tính lương Nhã — không lưu gì lên server, chỉ đọc chi ứng của Nhã trong tháng
/// (GET /api/ThongKe/luong-shipper-thang). Lương hiện tại là ô nhập tại chỗ để thử nhiều kịch bản.
/// Công thức: Còn nhận = Lương hiện tại + Thưởng đủ tháng − Ứng.
struct TinhLuongView: View {
    @Binding var isLoggedIn: Bool
    private let shipperTen = "Nhã"

    @State private var currentDate = Date()
    @State private var luong: LuongShipperDto?
    @State private var chiTieuMonthItems: [ChiTieuHangNgayDto] = []
    @State private var hasLoaded = false
    @State private var luongHienTaiText = Self.formatThousands("10000000")
    @State private var showUngDetail = false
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
                        Section { KetQuaCard(ketQua: ketQua) }
                            .listRowInsets(EdgeInsets(top: 18, leading: 16, bottom: 18, trailing: 16))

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
                            if let ghiChu = luong?.ghiChuDuThang {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Thưởng đủ tháng")
                                        Text(ghiChu).font(.caption).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    MoneyText(value: luong?.thuongDuThang ?? 0, color: .successColor)
                                }
                            }
                            Button { showUngDetail = true } label: {
                                HStack {
                                    Text("Đã ứng").foregroundColor(.primary)
                                    Spacer()
                                    MoneyText(value: luong?.chiUng ?? 0, color: .dangerColor)
                                    Image(systemName: "chevron.right")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundColor(.secondary.opacity(0.5))
                                }
                            }
                        } footer: {
                            Text("Còn nhận = Lương hiện tại + Thưởng đủ tháng − Đã ứng")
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

/// Số "Còn nhận" lớn ở đầu màn — xanh khi dương, đỏ khi âm.
private struct KetQuaCard: View {
    let ketQua: Double?

    private var color: Color {
        guard let ketQua else { return .secondary }
        return ketQua >= 0 ? .successColor : .dangerColor
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Còn nhận").font(.subheadline).foregroundColor(.secondary)
            if let ketQua {
                MoneyText(value: ketQua, font: .system(size: 36, weight: .bold, design: .rounded), color: color)
                Label(ketQua >= 0 ? "Chưa ứng quá lương" : "Đã ứng quá lương",
                      systemImage: ketQua >= 0 ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundColor(color)
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
