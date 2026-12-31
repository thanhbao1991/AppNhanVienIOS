import SwiftUI

/// Tab Ship — bản rút gọn của AppShipperAndroid (MainActivity + HoaDonAdapter), cùng API /api/shipper/*
/// nhưng lọc đơn ESC cho NGƯỜI ĐANG ĐĂNG NHẬP (CauHinhTaiKhoan.tenShip — admin không đi giao thì Nhã; Android là Khánh):
/// đơn Ship + đơn AppDatHang giao tận nơi (bỏ đơn nhận tại quán).
/// Giữ: danh sách đơn (bỏ ô tổng Tiền mặt/CK/Trả nợ trên cùng — chủ quán 30/12/2026), 4 thao tác Tiền mặt/Chuyển khoản/Ghi nợ
/// (= F1/F4/F12 Desktop)/Trả nợ. Bỏ: nút Tí nữa CK, dải chip theo nhóm, đọc TTS, dịch vụ nền SignalR, popup — tải lại khi mở tab,
/// kéo xuống hoặc quay lại app.
struct ShipView: View {
    @Binding var isLoggedIn: Bool
    @Environment(\.scenePhase) private var scenePhase
    @State private var currentDate = Date()
    @State private var hoaDons: [ShipperHoaDonDto] = []
    @State private var hasLoaded = false
    @State private var loadFailed = false
    @State private var loadGeneration = 0
    @State private var busyId: String?

    @State private var pending: PendingAction?
    @State private var traNoTarget: ShipperHoaDonDto?
    @State private var traNoInput = ""
    @State private var traNoConfirm: TraNoConfirm?
    @State private var alertMessage: String?

    var body: some View {
        voiThongBaoLoi(voiTraNo(voiXacNhan(khung)))
    }

    /// body tách nhiều phần (24/12/2026): máy build Intel của CI chậm, cả chuỗi modifier dài trong 1 biểu thức vượt giới
    /// hạn thời gian type-check ("unable to type-check this expression in reasonable time") → mỗi phần type-check riêng.
    private var khung: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ThanhTrenTab(isLoggedIn: $isLoggedIn) {
                    DateStepperBar(date: $currentDate) { Task { await load() } }
                }
                noiDung
            }
            .background(Color.appNen)
            // Thanh trên tự vẽ (ThanhTrenTab) thay thanh hệ thống.
            .toolbar(.hidden, for: .navigationBar)
        }
        .task { await load() }
        .onChange(of: scenePhase) { phase in
            if phase == .active && hasLoaded { Task { await load() } }
        }
    }

    @ViewBuilder
    private var noiDung: some View {
        if !hasLoaded {
            fullScreenLoading()
        } else {
            danhSach
        }
    }

    /// Đơn còn phải thu tiền — xếp nhóm trên. 31/12/2026 chủ quán: "các đơn đã (thu) nhìn chưa tách biệt".
    private var donChuaThu: [ShipperHoaDonDto] { hoaDons.filter(\.conThu) }
    /// Đơn đã xong (đã thu / CK / ghi nợ / trả ở quầy) — nhóm dưới, thẻ nhạt.
    private var donDaXong: [ShipperHoaDonDto] { hoaDons.filter { !$0.conThu } }

    /// 31/12/2026 theo AppQuanLy (tab Đơn): List .plain, mỗi đơn 1 thẻ. Chia 2 nhóm: "Chưa thu" (thẻ trắng viền xanh, có nút)
    /// ở trên, "Đã xong" (thẻ nhạt) ở dưới.
    private var danhSach: some View {
        List {
            if loadFailed {
                LoadErrorRow(text: "Chưa tải được danh sách đơn") { Task { await load() } }
                    .hangThe()
            }
            if hoaDons.isEmpty && !loadFailed {
                EmptyStateView(symbol: "bicycle", title: "Chưa có đơn ship", message: "Chưa có đơn ship hôm nay.")
                    .hangThe()
            }
            nhomDon("Chưa thu tiền", donChuaThu, .brandPrimary)
            nhomDon("Đã xong", donDaXong, .textMuted)
        }
        .danhSachThe()
        .refreshable { await load() }
    }

    @ViewBuilder
    private func nhomDon(_ ten: String, _ list: [ShipperHoaDonDto], _ mau: Color) -> some View {
        if !list.isEmpty {
            HStack(spacing: 6) {
                Circle().fill(mau).frame(width: 8, height: 8)
                Text("\(ten) · \(list.count) đơn")
                    .font(.footnote.bold())
                    .foregroundColor(mau)
            }
            .padding(.top, 6)
            .hangThe()
            ForEach(list, id: \.id) { hd in
                TheDonShip(hd: hd, busy: busyId == hd.id, disabled: busyId != nil) { action in
                    if action == .traNo { startTraNo(hd) } else { pending = PendingAction(hd: hd, kind: action) }
                }
                .hangThe()
            }
        }
    }

    private func voiXacNhan<V: View>(_ v: V) -> some View {
        let tieuDe: String = pending.map { "\($0.kind.label) — \($0.hd.tenHienThi)" } ?? ""
        let dangMo = Binding<Bool>(get: { pending != nil }, set: { if !$0 { pending = nil } })
        return v.confirmationDialog(tieuDe, isPresented: dangMo, titleVisibility: .visible, presenting: pending) { p in
            Button("Xác nhận \(p.kind.label.lowercased())", role: p.kind == .ghiNo ? ButtonRole.destructive : nil) {
                Task { await run(p.kind, hd: p.hd) }
            }
            Button("Huỷ", role: .cancel) {}
        } message: { p in
            Text(p.hd.conLai > 0 ? "Đơn còn \(HoaDonFormatting.money(p.hd.conLai))" : "")
        }
    }

    private func voiTraNo<V: View>(_ v: V) -> some View {
        // Chữ các hộp Trả nợ Y HỆT AppShipperAndroid MainActivity.startTraNo (chủ quán 31/12/2026: lấy app Khánh làm chuẩn).
        let tieuDe: String = traNoTarget.map { "Khách \($0.tenHienThi) đang nợ \(HoaDonFormatting.money($0.tongNo))" } ?? ""
        let moNhap = Binding<Bool>(get: { traNoTarget != nil }, set: { if !$0 { traNoTarget = nil } })
        let moXacNhan = Binding<Bool>(get: { traNoConfirm != nil }, set: { if !$0 { traNoConfirm = nil } })
        return v
            .alert(tieuDe, isPresented: moNhap, presenting: traNoTarget) { hd in
                TextField("Tổng tiền khách đưa (nghìn)", text: $traNoInput)
                    .keyboardType(.numberPad)
                Button("Tiếp tục") { checkTraNo(hd) }
                Button("Huỷ", role: .cancel) {}
            }
            // App Khánh: hộp xác nhận không có tiêu đề, chỉ 2 dòng Khách đưa / Dự kiến trả nợ.
            .alert("", isPresented: moXacNhan, presenting: traNoConfirm) { c in
                Button("Xác nhận") { Task { await run(.traNo, hd: c.hd, traNoNghin: c.nghin) } }
                Button("Huỷ", role: .cancel) {}
            } message: { c in
                Text("Khách đưa \(HoaDonFormatting.money(Double(c.nghin) * 1000))\nDự kiến trả nợ: \(HoaDonFormatting.money(c.duKien))")
            }
    }

    private func voiThongBaoLoi<V: View>(_ v: V) -> some View {
        let dangMo = Binding<Bool>(get: { alertMessage != nil }, set: { if !$0 { alertMessage = nil } })
        return v.alert(alertMessage ?? "", isPresented: dangMo) {
            Button("OK", role: .cancel) {}
        }
    }

    private func load() async {
        loadGeneration += 1
        let generation = loadGeneration
        let ymd = DateNavFormat.queryDate.string(from: currentDate)
        let list = await APIClient.shared.getShipperList(dateYmd: ymd, shipper: CauHinhTaiKhoan.tenShip)
        guard generation == loadGeneration else { return }
        // Đơn Ship + đơn app khách GIAO TẬN NƠI (chủ quán 03/12/2026). Đơn app "Nhận tại quán" cũng gắn
        // NguoiShip là người này nhưng không đi giao → bỏ.
        if let list { hoaDons = list.filter { $0.nhanTaiQuan != true } } else if !hasLoaded { hoaDons = [] }
        loadFailed = list == nil
        hasLoaded = true
    }

    private func startTraNo(_ hd: ShipperHoaDonDto) {
        traNoInput = ""
        traNoTarget = hd
    }

    private func checkTraNo(_ hd: ShipperHoaDonDto) {
        guard let nghin = Int(traNoInput.filter(\.isNumber)), nghin > 0 else {
            alertMessage = "Số tiền không hợp lệ."
            return
        }
        // Gõ cả số 0 (150000 thay vì 150) → hiểu thành 150 triệu, server sẽ trừ sạch nợ khách. Chặn từ 10 triệu.
        guard nghin < 10_000 else {
            alertMessage = "Nhập số nghìn. VD 150.000đ → 150"
            return
        }
        let khachDua = Double(nghin) * 1000
        guard khachDua > hd.shipperDaThu else {
            alertMessage = "Phải lớn hơn tiền đơn hôm nay \(HoaDonFormatting.money(hd.shipperDaThu))"
            return
        }
        // Server tự kẹp về tổng nợ (phần dư không ghi đâu cả) — báo trước để Nhã nhập lại/thối tiền.
        let toiDa = hd.shipperDaThu + hd.tongNo
        guard khachDua <= toiDa else {
            alertMessage = "Dư! Tối đa \(Int(toiDa / 1000)) (nợ \(HoaDonFormatting.money(hd.tongNo))"
                + (hd.shipperDaThu > 0 ? " + đơn hôm nay \(HoaDonFormatting.money(hd.shipperDaThu))" : "")
                + ")"
            return
        }
        traNoConfirm = TraNoConfirm(hd: hd, nghin: nghin, duKien: khachDua - hd.shipperDaThu)
    }

    private func run(_ kind: ShipAction, hd: ShipperHoaDonDto, traNoNghin: Int = 0) async {
        guard busyId == nil else { return }
        busyId = hd.id
        let result = await APIClient.shared.shipperAction(kind, id: hd.id, traNoNghin: traNoNghin)
        if result.success {
            await load()
        } else {
            alertMessage = result.message ?? "Cập nhật thất bại"
        }
        busyId = nil
    }
}

private struct PendingAction {
    let hd: ShipperHoaDonDto
    let kind: ShipAction
}

private struct TraNoConfirm {
    let hd: ShipperHoaDonDto
    let nghin: Int
    let duKien: Double
}

enum ShipAction {
    case tienMat, chuyenKhoan, tiNua, ghiNo, traNo

    var label: String {
        switch self {
        case .tienMat: return "Tiền mặt"
        case .chuyenKhoan: return "Chuyển khoản"
        case .tiNua: return "Tí nữa CK"
        case .ghiNo: return "Ghi nợ"
        case .traNo: return "Trả nợ"
        }
    }

    /// Chữ trên nút thao tác — 3 nút thanh toán ghi đúng phím tắt Desktop (chủ quán 2026-11-08), Trả nợ giữ chữ.
    var nutLabel: String {
        switch self {
        case .tienMat: return "F1"
        case .chuyenKhoan: return "F4"
        case .ghiNo: return "F12"
        default: return label
        }
    }

    var symbol: String {
        switch self {
        case .tienMat: return "banknote"
        case .chuyenKhoan: return "qrcode"
        case .tiNua: return "clock"
        case .ghiNo: return "book.closed"
        case .traNo: return "arrow.uturn.left.circle"
        }
    }

    var color: Color {
        switch self {
        case .tienMat: return .successColor
        case .chuyenKhoan: return .thongKeBlue
        case .tiNua: return .thongKeOrange
        case .ghiNo: return .dangerColor
        case .traNo: return .thongKePurple
        }
    }

    /// Endpoint /api/shipper/* — khớp ApiClient.kt bên AppShipperAndroid.
    var path: String {
        switch self {
        case .tienMat: return "shipperf1"
        case .chuyenKhoan: return "shipperf4"
        case .tiNua: return "shipper55"
        case .ghiNo: return "shipper12"
        case .traNo: return "shipper99"
        }
    }
}

/// Trạng thái suy từ GhiChuShipper (backend ghi "Tiền mặt…", "Chuyển khoản…", "Ghi nợ…", "Tí nữa…").
extension ShipperHoaDonDto {
    var status: ShipAction? {
        // Ghi nợ ở quầy (F12 Desktop) chỉ set NgayNo, không ghi GhiChuShipper.
        if let ngayNo, !ngayNo.isEmpty { return .ghiNo }
        let note = (ghiChuShipper ?? "").trimmingCharacters(in: .whitespaces).lowercased()
        if note.hasPrefix("tiền mặt") { return .tienMat }
        if note.hasPrefix("chuyển khoản") { return .chuyenKhoan }
        if note.hasPrefix("ghi nợ") { return .ghiNo }
        if note.hasPrefix("tí nữa") { return .tiNua }
        return nil
    }

    /// Đơn chưa shipper xử lý nhưng đã thu đủ ở chỗ khác (quầy / chuyển khoản tự động).
    var daThanhToanNoiKhac: Bool { status == nil && conLai <= 0 }

    /// Còn tiền phải thu (chưa F1/F4/F12, chưa trả ở quầy).
    var conThu: Bool { status == nil && conLai > 0 }

    /// Chỉ hiện nút mà backend (ShipperActionService) sẽ CHẤP NHẬN — AppShipperAndroid hiện đủ 4 nút cho
    /// mọi đơn chưa chọn kể cả đơn đã thu đủ (bấm vào mới bị server báo lỗi), iOS chặn trước:
    /// - Tiền mặt / CK: chưa shipper xử lý (GhiChuShipper trống) VÀ còn tiền thu — khớp F1/F4 Desktop.
    ///   Không có "Tí nữa CK" (Desktop không có phím tương ứng; Nhã ở quầy, khách CK thì SePay tự thu).
    /// - Ghi nợ (F12): như trên + đơn có gắn khách.
    /// - Trả nợ: khách có nợ cũ, đơn đã thu đủ, và đơn không phải CK/Ghi nợ.
    var actions: [ShipAction] {
        var list: [ShipAction] = []
        if status == nil && conLai > 0 {
            list = [.tienMat, .chuyenKhoan]
            if khachHangId != nil { list.append(.ghiNo) }
        }
        if khachHangId != nil && tongNo > 0 && conLai <= 0 && status != .chuyenKhoan && status != .ghiNo {
            list.append(.traNo)
        }
        return list
    }

    /// Tiền đơn shipper đã tự thu — server trừ khoản này khỏi tiền khách đưa khi tính Trả nợ (chỉ đếm
    /// thanh toán ghi chú "Shipper"). Đơn trả ở quầy thì shipper chưa thu gì → toàn bộ tiền đưa là trả nợ.
    var shipperDaThu: Double { status == .tienMat ? thanhTien : 0 }

    /// Backend nối "| Trả nợ: 150.000 ₫" vào GhiChuShipper sau mỗi lần trả nợ (ShipperActionService.TraNoAsync)
    /// — cộng các số đó lại. Dấu phân cách nghìn tuỳ culture server (. hoặc ,) nên chỉ lấy chữ số.
    var traNoDaThu: Double {
        guard let note = ghiChuShipper else { return 0 }
        return note.components(separatedBy: "Trả nợ:").dropFirst().reduce(0) { sum, part in
            let so = part.prefix { $0.isNumber || $0 == "." || $0 == "," || $0 == " " }.filter(\.isNumber)
            return sum + (Double(so) ?? 0)
        }
    }

    var gioShip: String? {
        guard let s = ngayShip, let r = s.range(of: #"T\d{2}:\d{2}"#, options: .regularExpression) else { return nil }
        return String(s[r].dropFirst())
    }
}

/// Thẻ 1 đơn — theo thẻ đơn AppQuanLyIOS (HoaDonRowView): cột trái icon trạng thái + giờ giao (rộng cố định để tên các thẻ
/// thẳng hàng), giữa tên/địa chỉ/SĐT, cột phải tiền + nhãn trạng thái nền đặc; dưới là nợ cũ + nút F1/F4/F12/Trả nợ.
/// Chưa thu: thẻ trắng viền xanh thương hiệu, nổi rõ. Đã xong: thẻ trắng không phủ màu, phần thông tin mờ đi (31/12/2026 chủ quán
/// thấy đơn đã thu và chưa thu nhìn giống nhau).
private struct TheDonShip: View {
    let hd: ShipperHoaDonDto
    let busy: Bool
    let disabled: Bool
    let onAction: (ShipAction) -> Void

    @ScaledMetric(relativeTo: .subheadline) private var rongCotPhai: CGFloat = 100
    @ScaledMetric(relativeTo: .caption2) private var rongCotIcon: CGFloat = 44

    /// Còn tiền phải thu → hiện số còn lại (đậm); đã xong → tiền đơn (xám).
    private var conThu: Bool { hd.conThu }

    private var mau: Color {
        if let s = hd.status { return s.color }
        return hd.daThanhToanNoiKhac ? .textMuted : .brandPrimary
    }

    private var icon: String {
        if let s = hd.status { return s.symbol }
        return hd.daThanhToanNoiKhac ? "checkmark" : "bicycle"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            dauThe
            if hd.tongNo > 0 { dongNo }
            if !hd.actions.isEmpty { hangNut }
        }
        .padding(12)
        .background(nen)
    }

    private var nen: TheNen {
        conThu ? TheNen(phu: Color.brandPrimary.opacity(0.05), vien: Color.brandPrimary.opacity(0.45)) : TheNen()
    }

    private var dauThe: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 4) {
                IconBadge(symbol: icon, color: mau)
                if let gio = hd.gioShip {
                    Text(gio).font(.caption).foregroundColor(.textMuted)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .frame(width: rongCotIcon)

            thongTinKhach
                .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 4) {
                MoneyText(value: conThu ? hd.conLai : hd.thanhTien, font: .subheadline.bold(),
                          color: conThu ? .primary : .textMuted)
                    .lineLimit(1).minimumScaleFactor(0.7)
                if let s = hd.status {
                    NhanTrangThai(text: s.label, color: s.color)
                } else if hd.daThanhToanNoiKhac {
                    NhanTrangThai(text: "Đã thanh toán", color: .textMuted)
                }
            }
            .frame(width: rongCotPhai, alignment: .trailing)
        }
        .opacity(conThu ? 1 : 0.55)
    }

    private var thongTinKhach: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(hd.tenHienThi).font(.subheadline.bold())
            if let dc = hd.diaChiText, !dc.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Image(systemName: "mappin.and.ellipse").font(.caption2)
                    Text(dc).font(.footnote)
                }
                .foregroundColor(.textMuted)
            }
            if let sdt = hd.soDienThoaiText, !sdt.isEmpty,
               let url = URL(string: "tel:\(sdt.filter { $0.isNumber || $0 == "+" })") {
                Link(destination: url) {
                    HStack(spacing: 4) {
                        Image(systemName: "phone.fill").font(.caption2)
                        Text(sdt).font(.footnote.weight(.semibold))
                    }
                    .foregroundColor(.brandPrimary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Chữ + màu Y HỆT AppShipperAndroid (debtBox: "Tổng nợ: 65.000 ₫", nền #FFF8E1, chữ #B8860B đậm) —
    /// chủ quán 31/12/2026: "lấy app Duy Khánh làm chuẩn".
    private var dongNo: some View {
        Text("Tổng nợ: \(HoaDonFormatting.money(hd.tongNo))")
            .font(.footnote.bold())
            .foregroundColor(Color(red: 0xB8 / 255, green: 0x86 / 255, blue: 0x0B / 255))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(Color(red: 0xFF / 255, green: 0xF8 / 255, blue: 0xE1 / 255), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    /// 1 hàng: F1 / F4 / F12 (+ Trả nợ nếu có) — nút nền đặc màu thao tác, chữ trắng.
    private var hangNut: some View {
        HStack(spacing: 8) {
            ForEach(hd.actions, id: \.self) { a in
                Button { onAction(a) } label: {
                    Text(a.nutLabel)
                        .font(.subheadline.bold())
                        .lineLimit(1)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(a.color))
                }
                .buttonStyle(.plain)
                .disabled(disabled)
                .opacity(disabled && !busy ? 0.5 : 1)
            }
        }
        .overlay { if busy { ProgressView().tint(.white) } }
    }
}
