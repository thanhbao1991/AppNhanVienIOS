import SwiftUI

/// Từng khoản ứng trong tháng — mở NGAY TRONG thẻ Lương khi chạm "Đã ứng" (chủ quán 31/12/2026: "mở ra chi tiết chứ đừng mở màn
/// mới"; trước là sheet riêng). Chia theo ngày, mới trước; không có dòng Tổng cộng (số tổng đã nằm ở dòng "Đã ứng").
/// Mỗi khoản: cột trái chữ cái đầu người nhập + giờ, giữa tên người nhập + ghi chú, phải số tiền + nhãn #tháng/#ngày.
/// Người khác nhập hộ (vd chủ quán) tô cam để dễ thấy.
struct DanhSachUng: View {
    /// Người được ứng (tên hiển thị) — dòng do người khác nhập tô cam.
    let chuSoHuu: String
    let items: [ChiTieuHangNgayDto]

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
        VStack(alignment: .leading, spacing: 4) {
            if items.isEmpty {
                Text("Chưa có khoản ứng nào")
                    .font(.footnote)
                    .foregroundColor(.textMuted)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            }
            ForEach(theoNgay) { ngay in
                Text(ngay.tieuDe)
                    .font(.caption.bold())
                    .foregroundColor(.textMuted)
                    .padding(.top, 6)
                ForEach(ngay.items) { item in
                    DongUng(item: item, chuSoHuu: chuSoHuu)
                }
            }
        }
    }
}

private struct DongUng: View {
    let item: ChiTieuHangNgayDto
    let chuSoHuu: String

    @ScaledMetric(relativeTo: .caption) private var rongCotIcon: CGFloat = 40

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
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 2) {
                ChuCaiTron(ten: nguoiNhap, color: mauNguoi, size: 28)
                Text(HoaDonFormatting.time(item.ngayGio))
                    .font(.caption2).foregroundColor(.textMuted)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(width: rongCotIcon)

            VStack(alignment: .leading, spacing: 2) {
                Text(nhapHo ? "\(nguoiNhap) nhập hộ" : nguoiNhap)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(nhapHo ? .orange : .primary)
                if let ghiChu {
                    Text(ghiChu).font(.footnote).foregroundColor(.textMuted).lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 3) {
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
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(nhapHo ? Color.orange.opacity(0.10) : Color.appNen.opacity(0.6))
        )
    }
}

/// Ngày nghỉ trong tháng — mở NGAY TRONG thẻ Lương khi chạm "Thưởng chuyên cần" (31/12/2026 bỏ sheet riêng). Máy chủ lấy từ câu
/// trả lời hằng ngày ở AppQuanLyIOS.
struct DanhSachNgayNghi: View {
    let ngayNghi: [String]?
    let ghiChu: String?

    private var ngays: [Date] { (ngayNghi ?? []).compactMap { HoaDonFormatting.parseIso($0) }.sorted() }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if ngayNghi == nil {
                // Máy chủ chưa gửi danh sách ngày (bản cũ) — chỉ có câu tóm tắt.
                Text(ghiChu ?? "").font(.footnote).foregroundColor(.textMuted)
            } else if ngays.isEmpty {
                Text("Chưa nghỉ ngày nào")
                    .font(.footnote)
                    .foregroundColor(.textMuted)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            } else {
                ForEach(ngays, id: \.self) { d in
                    HStack(spacing: 10) {
                        IconBadge(symbol: "moon.zzz.fill", color: .orange, size: 28)
                        Text(DateNavFormat.weekdayTitle.string(from: d).capitalizedFirst)
                            .font(.subheadline.weight(.medium))
                        Spacer()
                    }
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.orange.opacity(0.08)))
                }
            }
        }
    }
}
