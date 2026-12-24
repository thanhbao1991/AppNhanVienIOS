import SwiftUI

/// Tab Ship — bản rút gọn của AppShipperAndroid (MainActivity + HoaDonAdapter), cùng API /api/shipper/*
/// nhưng lọc đơn ESC cho shipper "Nhã" (Android là Khánh): đơn Ship + đơn AppDatHang giao tận nơi (bỏ đơn nhận tại quán).
/// Giữ: tổng Tiền mặt/CK/Trả nợ trong ngày, danh sách đơn, 4 thao tác Tiền mặt/Chuyển khoản/Ghi nợ
/// (= F1/F4/F12 Desktop)/Trả nợ. Bỏ: nút Tí nữa CK, dải chip theo nhóm, đọc TTS, dịch vụ nền SignalR, popup — tải lại khi mở tab,
/// kéo xuống hoặc quay lại app.
struct ShipView: View {
    static let shipper = "Nhã"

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
            noiDung
                // Ngày nằm giữa thanh trên (giữa tài khoản và chuông) — tiết kiệm chỗ (chủ quán 2026-11-08).
                .toolbar { ToolbarItem(placement: .principal) { DateStepperBar(date: $currentDate) { Task { await load() } } } }
                .navigationBarTitleDisplayMode(.inline)
                .staffToolbar(isLoggedIn: $isLoggedIn)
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

    private var danhSach: some View {
        List {
            if loadFailed {
                Section { LoadErrorRow(text: "Chưa tải được danh sách đơn") { Task { await load() } } }
            }
            Section { summaryRow }
            if hoaDons.isEmpty && !loadFailed {
                Section {
                    EmptyStateView(symbol: "bicycle", title: "Chưa có đơn ship",
                                   message: "Chưa có đơn ship hôm nay.")
                }
            }
            ForEach(Array(hoaDons.enumerated()), id: \.element.id) { index, hd in
                Section {
                    ShipOrderRows(hd: hd, busy: busyId == hd.id, disabled: busyId != nil) { action in
                        if action == .traNo { startTraNo(hd) } else { pending = PendingAction(hd: hd, kind: action) }
                    }
                } header: {
                    if index == 0 { Text("\(hoaDons.count) đơn") }
                }
            }
        }
        .listStyle(.insetGrouped)
        .nenApp()
        .refreshable { await load() }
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
        let tieuDe: String = traNoTarget.map { "\($0.tenHienThi) đang nợ \(HoaDonFormatting.money($0.tongNo))" } ?? ""
        let moNhap = Binding<Bool>(get: { traNoTarget != nil }, set: { if !$0 { traNoTarget = nil } })
        let moXacNhan = Binding<Bool>(get: { traNoConfirm != nil }, set: { if !$0 { traNoConfirm = nil } })
        return v
            .alert(tieuDe, isPresented: moNhap, presenting: traNoTarget) { hd in
                TextField("VD: 150", text: $traNoInput)
                    .keyboardType(.numberPad)
                Button("Tiếp tục") { checkTraNo(hd) }
                Button("Huỷ", role: .cancel) {}
            } message: { _ in
                Text("Tổng tiền khách đưa (nghìn). VD 150.000đ → 150")
            }
            .alert("Xác nhận trả nợ", isPresented: moXacNhan, presenting: traNoConfirm) { c in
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

    /// Tự cộng từ danh sách đơn của Nhã — KHÔNG dùng /api/shipper/summary vì API đó gộp mọi khoản thu
    /// ghi chú "Shipper" (lẫn cả của Khánh qua AppShipperAndroid).
    private var summaryRow: some View {
        let tienMat = hoaDons.filter { $0.status == .tienMat }.reduce(0) { $0 + $1.thanhTien }
        let ck = hoaDons.filter { $0.status == .chuyenKhoan }.reduce(0) { $0 + $1.thanhTien }
        let traNo = hoaDons.reduce(0) { $0 + $1.traNoDaThu }
        return HStack(spacing: 0) {
            summaryCell("Tiền mặt", tienMat, .successColor)
            Divider().frame(height: 32)
            summaryCell("Chuyển khoản", ck, .thongKeBlue)
            Divider().frame(height: 32)
            summaryCell("Trả nợ", traNo, .thongKePurple)
        }
        .padding(.vertical, 4)
    }

    private func summaryCell(_ title: String, _ value: Double, _ color: Color) -> some View {
        VStack(spacing: 3) {
            Text(title).font(.caption).foregroundColor(.secondary)
            MoneyText(value: value, font: .subheadline.weight(.semibold), color: color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private func load() async {
        loadGeneration += 1
        let generation = loadGeneration
        let ymd = DateNavFormat.queryDate.string(from: currentDate)
        let list = await APIClient.shared.getShipperList(dateYmd: ymd, shipper: Self.shipper)
        guard generation == loadGeneration else { return }
        // Đơn Ship + đơn app khách GIAO TẬN NƠI (chủ quán 03/12/2026). Đơn app "Nhận tại quán" cũng gắn
        // NguoiShip=Nhã nhưng không đi giao → bỏ.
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

/// Các dòng của 1 đơn trong Section: thông tin khách → liên hệ/nợ → nút thao tác.
private struct ShipOrderRows: View {
    let hd: ShipperHoaDonDto
    let busy: Bool
    let disabled: Bool
    let onAction: (ShipAction) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(hd.tenHienThi).font(.headline)
                if let dc = hd.diaChiText, !dc.isEmpty {
                    Text(dc).font(.subheadline).foregroundColor(.secondary)
                }
                if let gio = hd.gioShip {
                    Label("Giao lúc \(gio)", systemImage: "clock")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 6) {
                // Còn tiền phải thu → số còn lại (đậm); đã xong → tiền đơn (mờ).
                let conThu = hd.status == nil && hd.conLai > 0
                MoneyText(value: conThu ? hd.conLai : hd.thanhTien, font: .headline,
                          color: conThu ? .primary : .secondary)
                if let s = hd.status {
                    badge(s.label, s.symbol, s.color)
                } else if hd.daThanhToanNoiKhac {
                    badge("Đã thanh toán", "checkmark.circle.fill", .secondary)
                }
            }
        }
        .padding(.vertical, 4)

        if let sdt = hd.soDienThoaiText, !sdt.isEmpty,
           let url = URL(string: "tel:\(sdt.filter { $0.isNumber || $0 == "+" })") {
            Link(destination: url) {
                HStack {
                    Label(sdt, systemImage: "phone.fill")
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundColor(.secondary.opacity(0.5))
                }
            }
        }

        if hd.tongNo > 0 {
            HStack {
                Label("Khách đang nợ", systemImage: "exclamationmark.triangle.fill")
                    .foregroundColor(.dangerColor)
                Spacer()
                MoneyText(value: hd.tongNo, font: .body.weight(.semibold), color: .dangerColor)
            }
            .font(.subheadline)
        }

        let actions = hd.actions
        if !actions.isEmpty {
            // 1 dòng: F1 / F4 / F12 (+ Trả nợ nếu có).
            HStack(spacing: 10) {
                ForEach(actions, id: \.self) { a in
                    Button { onAction(a) } label: {
                        Text(a.nutLabel)
                            .font(.headline)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.bordered)
                    .tint(a.color)
                    .disabled(disabled)
                }
            }
            .padding(.vertical, 6)
            .overlay { if busy { ProgressView() } }
        }
    }

    private func badge(_ text: String, _ symbol: String, _ color: Color) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .foregroundColor(color)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(color.opacity(0.12), in: Capsule())
    }
}
