import SwiftUI

/// Thống kê theo NGÀY — cùng 7 endpoint /api/ThongKe và cùng số liệu với Desktop. Bản nhân viên chỉ
/// XEM: mỗi mục là 1 thẻ chạm mở rộng tại chỗ — y AppQuanLy trừ thẻ tổng quan đầu tab (chủ quán 31/12/2026).
/// 31/12/2026 làm lại theo AppQuanLyIOS ThongKeView (chủ quán "xem appquanly mà học theo"): thanh trên tự vẽ, ScrollView thẻ
/// StatCard thay List kiểu Cài đặt.
struct ThongKeView: View {
    @Binding var isLoggedIn: Bool
    @State private var currentDate = Date()
    @State private var chiTieu: ThongKeChiTieuDto?
    @State private var congNo: ThongKeCongNoDto?
    @State private var thanhToan: ThongKeThanhToanDto?
    @State private var doanhThu: ThongKeDoanhThuNgayDto?
    @State private var traNo: ThongKeTraNoNgayDto?
    @State private var chuaThanhToan: ThongKeDonChuaThanhToanDto?
    @State private var tongNo: TongNoDto?
    @State private var giamGia: ThongKeGiamGiaDto?
    @State private var xuTang: ThongKeXuQuanTangDto?
    @State private var hasLoaded = false
    /// Có ít nhất 1 API lỗi ở lượt tải gần nhất — hiện dòng "Thử lại" thay vì im lặng để mục biến mất.
    @State private var loadFailed = false
    /// Số thứ tự lượt `load()` — lượt cũ về sau lượt mới (đổi ngày nhanh) phải bị bỏ, không được ghi đè.
    @State private var loadGeneration = 0
    /// Ngày mà dữ liệu đang giữ thuộc về (yyyy-M-d).
    @State private var loadedKey = ""

    /// Tiền mặt tại quán trừ chi tiêu ngày — số tiền mặt lẽ ra còn trong ngăn kéo (Desktop tự cộng 2 API).
    private var kiemTien: Double? {
        guard let tm = thanhToan?.danhSachTienMat.first?.soTien, let chi = chiTieu?.chiTieuNgay else { return nil }
        return tm - chi
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ThanhTrenTab(isLoggedIn: $isLoggedIn) {
                    DateStepperBar(date: $currentDate) { Task { await load() } }
                }
                if !hasLoaded {
                    fullScreenLoading()
                } else {
                    ScrollView {
                        VStack(spacing: 10) {
                            if loadFailed {
                                LoadErrorRow(text: "Chưa tải được một số mục") { Task { await load() } }
                            }
                            detailRows
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .background(Color.appNen)
                    .refreshable { await load() }
                }
            }
            .background(Color.appNen)
            // Thanh trên tự vẽ (ThanhTrenTab) thay thanh hệ thống.
            .toolbar(.hidden, for: .navigationBar)
        }
        .task { await load() }
    }

    // Thứ tự + icon + chữ Y HỆT AppQuanLyIOS ThongKeView (chủ quán 31/12/2026: "giống nhau đi, trừ ô to trên cùng"):
    // Thanh toán (dòng cuối Kiểm tiền), Doanh thu, Công nợ, Khách trả nợ, Chi tiêu, Chưa thanh toán, Tổng nợ, Giảm giá,
    // Xu quán tặng. Khác AppQuanLy: không có thẻ tổng quan đầu tab; chi tiết mở ngay trong thẻ, không mở màn mới.
    // Tách 2 khối cho máy build Intel của CI type-check kịp.
    @ViewBuilder
    private var detailRows: some View {
        theNuaTren
        theNuaDuoi
    }

    @ViewBuilder
    private var theNuaTren: some View {
        if let thanhToan {
            // Mở sẵn (chủ quán 31/12/2026: "card thanh toán luôn mở sẵn") — Kiểm tiền ở dòng cuối luôn thấy ngay.
            StatCard(icon: "creditcard", title: "Thanh toán", value: thanhToan.tongTienMat + thanhToan.tongChuyenKhoan, color: .thongKeBlue, moSan: true) {
                ForEach(thanhToan.danhSachTienMat) { AmountRow(label: $0.ten, value: $0.soTien) }
                // Nạp Xu tiền mặt qua nhân viên (SePay dừng): tiền trong két nhưng dòng riêng, không cộng vào tổng/Kiểm tiền
                // (chủ quán 31/12/2026, giống Desktop).
                if let napTm = thanhToan.tongNapXuTienMat, napTm > 0 {
                    AmountRow(label: "Nạp Xu (tiền mặt)", value: napTm)
                }
                if thanhToan.tongChuyenKhoan > 0 {
                    AmountRow(label: "Chuyển khoản", value: thanhToan.tongChuyenKhoan)
                }
                // Khớp Desktop: Nạp Xu = tiền thật vào ngân hàng; Xu = khách trả bằng ví, không phải
                // tiền thật — cả 2 không nằm trong tổng/Kiểm tiền.
                if let napXu = thanhToan.tongNapXu, napXu > 0 {
                    AmountRow(label: "Nạp Xu", value: napXu)
                }
                if let xu = thanhToan.tongViXu, xu > 0 {
                    AmountRow(label: "Xu (ví khách)", sub: thanhToan.xuViPhu, value: xu, color: .textMuted)
                }
                if let kiemTien {
                    AmountRow(label: "Kiểm tiền", value: kiemTien, color: .thongKeBlue)
                }
            }
        }
        if let doanhThu {
            StatCard(icon: "chart.line.uptrend.xyaxis", title: "Doanh thu", value: doanhThu.tongDoanhThu, color: .thongKeGreen) {
                ForEach(doanhThu.danhSach) { AmountRow(label: $0.ten, value: $0.doanhThu) }
            }
        }
        if let congNo {
            StatCard(icon: "exclamationmark.triangle", title: "Công nợ", value: congNo.tongCongNoNgay, color: .thongKeBrown) {
                ForEach(congNo.danhSachCongNoNgay) { AmountRow(label: $0.tenKhachHang, value: $0.soTienNo) }
            }
        }
        if let traNo {
            StatCard(icon: "checkmark.circle", title: "Khách trả nợ", value: traNo.tongTraNoTaiQuan + traNo.tongTraNoShipper, color: .thongKePurple) {
                SubTotalRow(label: "Trả nợ tại quán", value: traNo.tongTraNoTaiQuan, color: .thongKePurple)
                ForEach(traNo.traNoTaiQuan) { AmountRow(label: $0.tenKhachHang, value: $0.soTien) }
                SubTotalRow(label: "Trả nợ shipper", value: traNo.tongTraNoShipper, color: .thongKePurple)
                ForEach(traNo.traNoShipper) { AmountRow(label: $0.tenKhachHang, value: $0.soTien) }
            }
        }
    }

    @ViewBuilder
    private var theNuaDuoi: some View {
        if let chiTieu {
            StatCard(icon: "banknote", title: "Chi tiêu", value: chiTieu.chiTieuNgay + chiTieu.chiTieuThang, color: .thongKeRed) {
                SubTotalRow(label: "Chi tiêu ngày", value: chiTieu.chiTieuNgay, color: .thongKeRed)
                ForEach(chiTieu.danhSachChiTieuNgay) { AmountRow(label: $0.ten, value: $0.soTien) }
                // "Tháng" ở đây = dòng đánh dấu Bill tháng của NGÀY này, không phải cả tháng.
                SubTotalRow(label: "Chi tiêu tháng", value: chiTieu.chiTieuThang, color: .thongKeRed)
                ForEach(chiTieu.danhSachChiTieuThang) { AmountRow(label: $0.ten, value: $0.soTien) }
            }
        }
        if let chuaThanhToan {
            StatCard(icon: "clock", title: "Chưa thanh toán", value: chuaThanhToan.tongChuaThanhToan, color: .thongKeTeal) {
                ForEach(chuaThanhToan.danhSach) { AmountRow(label: $0.tenKhachHang, value: $0.soTien) }
            }
        }
        if let tongNo {
            StatCard(icon: "chart.bar", title: "Tổng nợ", value: tongNo.tongConLai, color: .thongKeOrange) {
                ForEach(tongNo.danhSach) { AmountRow(label: $0.tenKhachHang, value: $0.tongConLai) }
            }
        }
        if let giamGia {
            // AppQuanLy: mỗi nhóm phân loại 1 dòng, bấm mở màn danh sách đơn. Ở đây liệt kê luôn từng đơn dưới nhóm.
            StatCard(icon: "tag", title: "Giảm giá", value: giamGia.tongGiamGia, color: .thongKePurple) {
                NhomDonGiam(nhom: giamGia.nhom ?? [], mau: .thongKePurple)
            }
        }
        if let xuTang {
            StatCard(icon: "gift", title: "Xu quán tặng", value: xuTang.tong, color: .thongKeXu) {
                Text("Khách trả bằng Xu quán tặng — đã trừ khỏi Doanh thu")
                    .font(.caption)
                    .foregroundColor(.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                NhomDonGiam(nhom: xuTang.nhom, mau: .thongKeXu)
            }
        }
    }

    private func load() async {
        let cal = Calendar.current
        let ngay = cal.component(.day, from: currentDate)
        let thang = cal.component(.month, from: currentDate)
        let nam = cal.component(.year, from: currentDate)
        loadGeneration += 1
        let generation = loadGeneration
        let key = "\(nam)-\(thang)-\(ngay)"

        // Sang ngày khác: số của ngày cũ không được ở lại trên màn (kể cả khi API ngày mới lỗi).
        // Cùng ngày (kéo refresh/thử lại): giữ số cũ, API nào lỗi thì mục đó không bị mất.
        if key != loadedKey {
            chiTieu = nil; congNo = nil; thanhToan = nil; doanhThu = nil
            traNo = nil; chuaThanhToan = nil; tongNo = nil; giamGia = nil; xuTang = nil
            hasLoaded = false
        }

        async let a = APIClient.shared.getThongKeChiTieu(ngay: ngay, thang: thang, nam: nam)
        async let b = APIClient.shared.getThongKeCongNo(ngay: ngay, thang: thang, nam: nam)
        async let c = APIClient.shared.getThongKeThanhToan(ngay: ngay, thang: thang, nam: nam)
        async let d = APIClient.shared.getThongKeDoanhThu(ngay: ngay, thang: thang, nam: nam)
        async let e = APIClient.shared.getThongKeTraNo(ngay: ngay, thang: thang, nam: nam)
        async let f = APIClient.shared.getThongKeDonChuaThanhToan(ngay: ngay, thang: thang, nam: nam)
        async let g = APIClient.shared.getTongNo()
        async let i = APIClient.shared.getThongKeGiamGiaNgay(ngay: ngay, thang: thang, nam: nam)
        async let j = APIClient.shared.getThongKeXuQuanTangNgay(ngay: ngay, thang: thang, nam: nam)

        let r = await (a, b, c, d, e, f, g)
        let giamGiaMoi = await i
        let xuTangMoi = await j
        guard generation == loadGeneration else { return }   // đã có lượt load mới hơn — bỏ kết quả cũ

        giamGia = giamGiaMoi ?? giamGia
        xuTang = xuTangMoi ?? xuTang

        chiTieu = r.0 ?? chiTieu
        congNo = r.1 ?? congNo
        thanhToan = r.2 ?? thanhToan
        doanhThu = r.3 ?? doanhThu
        traNo = r.4 ?? traNo
        chuaThanhToan = r.5 ?? chuaThanhToan
        tongNo = r.6 ?? tongNo
        loadFailed = r.0 == nil || r.1 == nil || r.2 == nil || r.3 == nil || r.4 == nil
            || r.5 == nil || r.6 == nil || giamGiaMoi == nil
        loadedKey = key
        hasLoaded = true
    }
}

/// Màu từng mục lấy Y HỆT hex dùng trong ThongKeTabControl.xaml.cs (Desktop).
extension Color {
    static let thongKeBlue = Color(red: 0x0B / 255, green: 0x61 / 255, blue: 0xD6 / 255)
    static let thongKeGreen = Color(red: 0x0F / 255, green: 0x51 / 255, blue: 0x32 / 255)
    static let thongKeBrown = Color(red: 0x97 / 255, green: 0x4A / 255, blue: 0x05 / 255)
    static let thongKePurple = Color(red: 0x6D / 255, green: 0x28 / 255, blue: 0xD9 / 255)
    static let thongKeRed = Color(red: 0xDC / 255, green: 0x26 / 255, blue: 0x26 / 255)
    static let thongKeTeal = Color(red: 0x03 / 255, green: 0x69 / 255, blue: 0xA1 / 255)
    static let thongKeOrange = Color(red: 0xF9 / 255, green: 0x73 / 255, blue: 0x16 / 255)
    /// Màu chữ Xu — y AppQuanLyIOS.
    static let thongKeXu = Color(red: 0xB4 / 255, green: 0x53 / 255, blue: 0x09 / 255)
}

extension ThongKeThanhToanDto {
    /// Dòng phụ dưới "Xu (ví khách)" — y AppQuanLyIOS: Xu khách nạp vẫn là doanh thu, Xu quán tặng thì không. nil = backend cũ.
    var xuViPhu: String? {
        guard let xu = tongViXu, let tang = tongViXuThuong else { return nil }
        return "Xu nạp \(HoaDonFormatting.money(xu - tang)) · Xu tặng \(HoaDonFormatting.money(tang))"
    }
}

/// Thẻ Giảm giá / Xu quán tặng mở ra: mỗi nhóm (Đơn quán / App / Mua hộ…) 1 dòng tổng, dưới là từng đơn.
private struct NhomDonGiam: View {
    let nhom: [GiamGiaNhomDto]
    let mau: Color

    var body: some View {
        ForEach(nhom, id: \.ten) { n in
            SubTotalRow(label: n.ten, value: n.tong, color: mau)
            ForEach(n.danhSach) { AmountRow(label: $0.tenKhachHang, value: $0.soTien) }
        }
    }
}
