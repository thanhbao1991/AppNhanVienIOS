import SwiftUI

/// Từng khoản ứng trong tháng (chạm "Đã ứng" ở tab Lương) — chia theo ngày, mới trước. 31/12/2026 chủ quán: "xấu quá làm lại", bỏ
/// Tổng cộng, thêm người nhập + bill tháng; rồi "xem appquanly mà học theo" → mỗi khoản 1 thẻ như thẻ Chi tiêu AppQuanLy: cột trái
/// chữ cái đầu người nhập + giờ, giữa tên người nhập + ghi chú, phải số tiền + nhãn #tháng/#ngày. Người khác nhập hộ (vd chủ
/// quán) tô cam để dễ thấy.
struct ChiTieuThangDetailSheet: View {
    let ten: String
    /// Người được ứng (tên hiển thị) — dòng do người khác nhập tô cam.
    let chuSoHuu: String
    let items: [ChiTieuHangNgayDto]

    @Environment(\.dismiss) private var dismiss

    private struct Ngay: Identifiable {
        let id: String
        let tieuDe: String
        let items: [ChiTieuHangNgayDto]
    }

    private var theoNgay: [Ngay] {
        let nhom = Dictionary(grouping: items) { String(($0.ngay ?? $0.ngayGio ?? "").prefix(10)) }
        return nhom.keys.sorted(by: >).map { khoa in
            let list = (nhom[khoa] ?? []).sorted { ($0.ngayGio ?? "") > ($1.ngayGio ?? "") }
            // parseIso chỉ đọc dạng có giờ ("…T00:00:00") — khoá nhóm là "yyyy-MM-dd" nên nối thêm giờ.
            let tieuDe = HoaDonFormatting.parseIso(khoa + "T00:00:00")
                .map { DateNavFormat.weekdayTitle.string(from: $0).capitalizedFirst } ?? khoa
            return Ngay(id: khoa, tieuDe: tieuDe, items: list)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if items.isEmpty {
                    EmptyStateView(symbol: "tray", title: "Chưa có khoản ứng nào").hangThe()
                }
                ForEach(theoNgay) { ngay in
                    Text(ngay.tieuDe)
                        .font(.footnote.bold())
                        .foregroundColor(.textMuted)
                        .padding(.top, 6)
                        .hangThe()
                    ForEach(ngay.items) { item in
                        TheUng(item: item, chuSoHuu: chuSoHuu).hangThe()
                    }
                }
            }
            .danhSachThe()
            .navigationTitle(ten)
            .navigationBarTitleDisplayMode(.inline)
            .thanhTrenThuongHieu()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Xong") { dismiss() }.foregroundColor(.white) }
            }
        }
        .presentationDetents([.large])
    }
}

private struct TheUng: View {
    let item: ChiTieuHangNgayDto
    let chuSoHuu: String

    @ScaledMetric(relativeTo: .caption) private var rongCotIcon: CGFloat = 44

    private var nguoiNhap: String {
        let t = item.tenTaiKhoan?.trimmingCharacters(in: .whitespaces) ?? ""
        return t.isEmpty ? "Không rõ" : t
    }

    /// Người khác nhập hộ (không phải chính người được ứng) → cam.
    private var nhapHo: Bool { nguoiNhap != chuSoHuu }
    private var mauNguoi: Color { nhapHo ? .orange : .brandPrimary }
    private var mauLoai: Color { item.billThang ? .brandPrimary : .successColor }

    private var ghiChu: String? {
        let g = item.ghiChu?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return g.isEmpty ? nil : g
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 4) {
                ChuCaiTron(ten: nguoiNhap, color: mauNguoi)
                Text(HoaDonFormatting.time(item.ngayGio))
                    .font(.caption).foregroundColor(.textMuted)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(width: rongCotIcon)

            VStack(alignment: .leading, spacing: 4) {
                Text(nhapHo ? "\(nguoiNhap) nhập hộ" : nguoiNhap)
                    .font(.subheadline.bold())
                    .foregroundColor(nhapHo ? .orange : .primary)
                if let ghiChu {
                    Text(ghiChu).font(.footnote).foregroundColor(.textMuted).lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                MoneyText(value: item.thanhTien, font: .subheadline.bold())
                    .lineLimit(1)
                Text(item.billThang ? "#tháng" : "#ngày")
                    .font(.caption2.bold())
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(mauLoai.opacity(0.15))
                    .foregroundColor(mauLoai)
                    .clipShape(Capsule())
            }
        }
        .padding(12)
        .background(TheNen(phu: nhapHo ? Color.orange.opacity(0.10) : nil))
    }
}
