import SwiftUI

/// Từng khoản ứng trong tháng (chạm "Đã ứng" ở tab Lương) — chia theo ngày, mới trước. Làm lại 31/12/2026 (chủ quán: "xấu quá
/// làm lại", bỏ Tổng cộng, thêm người nhập + bill tháng): mỗi dòng có chữ cái đầu + tên người nhập, giờ nhập, nhãn "Bill tháng",
/// ghi chú. Người khác nhập hộ (vd chủ quán) tô cam để dễ thấy.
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
            let tieuDe = HoaDonFormatting.parseIso(khoa).map { DateNavFormat.weekdayTitle.string(from: $0).capitalizedFirst } ?? khoa
            return Ngay(id: khoa, tieuDe: tieuDe, items: list)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if items.isEmpty {
                    Section { EmptyStateView(symbol: "tray", title: "Chưa có khoản ứng nào") }
                }
                ForEach(theoNgay) { ngay in
                    Section {
                        ForEach(ngay.items) { item in
                            DongUng(item: item, chuSoHuu: chuSoHuu)
                        }
                    } header: {
                        Text(ngay.tieuDe)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                            .textCase(nil)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .nenApp()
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

private struct DongUng: View {
    let item: ChiTieuHangNgayDto
    let chuSoHuu: String

    private static let gioFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.locale = Locale(identifier: "vi_VN")
        return f
    }()

    private var nguoiNhap: String {
        let t = item.tenTaiKhoan?.trimmingCharacters(in: .whitespaces) ?? ""
        return t.isEmpty ? "Không rõ" : t
    }

    /// Người khác nhập hộ (không phải chính người được ứng) → cam.
    private var nhapHo: Bool { nguoiNhap != chuSoHuu }
    private var mau: Color { nhapHo ? .orange : .brandPrimary }

    private var gio: String? {
        HoaDonFormatting.parseIso(item.ngayGio).map { Self.gioFormatter.string(from: $0) }
    }

    private var ghiChu: String? {
        let g = item.ghiChu?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return g.isEmpty ? nil : g
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(String(nguoiNhap.prefix(1)).uppercased())
                .font(.subheadline.weight(.bold))
                .foregroundColor(mau)
                .frame(width: 36, height: 36)
                .background(mau.opacity(0.14), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(nguoiNhap)
                        .font(.body.weight(.medium))
                        .foregroundColor(nhapHo ? .orange : .primary)
                    if let gio {
                        Text(gio).font(.footnote).foregroundColor(.secondary).monospacedDigit()
                    }
                }
                if item.billThang || ghiChu != nil {
                    HStack(spacing: 6) {
                        if item.billThang {
                            Text("Bill tháng")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.brandPrimary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.brandPrimary.opacity(0.12), in: Capsule())
                        }
                        if let ghiChu {
                            Text(ghiChu).font(.footnote).foregroundColor(.secondary).lineLimit(2)
                        }
                    }
                }
            }

            Spacer(minLength: 8)

            MoneyText(value: item.thanhTien, font: .body.weight(.semibold))
                .lineLimit(1)
        }
        .padding(.vertical, 4)
    }
}
