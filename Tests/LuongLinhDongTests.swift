import XCTest
@testable import AppNhanVienIOS

/// Lương theo ca của người làm linh động — bài này Y HỆT ở hai app để chắc hai bên ra cùng số (03/01/2027).
final class LuongLinhDongTests: XCTestCase {
    private func ngay(_ thang: Int, full: Int, den6h: Int, nghi: Int = 0, chuaRo: Int = 0) -> LuongLinhDongDto {
        LuongLinhDongDto(soNgayThang: thang, soNgayFull: full, soNgayDen6h: den6h, soNgayNghi: nghi, soNgayChuaRoCa: chuaRo)
    }

    /// Số ví dụ, không phải lương thật (repo công khai).
    private let muc = MucLuongLinhDong(full: 12_000_000, den6h: 6_000_000)

    func test_caThangMotCa_raDungMucThang_moiDoDaiThang() {
        for n in [28, 29, 30, 31] {
            XCTAssertEqual(muc.conNhan(ngay(n, full: n, den6h: 0), thuong: 0, ung: 0), 12_000_000)
            XCTAssertEqual(muc.conNhan(ngay(n, full: 0, den6h: n), thuong: 0, ung: 0), 6_000_000)
        }
    }

    func test_tronCa_congTruocRoiMoiLamTron() {
        // 1.161.290,32 + 193.548,39 = 1.354.838,71 — làm tròn từng dòng trước thì thiếu 1đ.
        XCTAssertEqual(muc.conNhan(ngay(31, full: 3, den6h: 1), thuong: 0, ung: 0), 1_354_839)
        // Nghỉ 1 ngày không tính tiền, có thưởng + ứng.
        XCTAssertEqual(muc.conNhan(ngay(31, full: 12, den6h: 18, nghi: 1), thuong: 0, ung: 1_800_000), 6_329_032)
        XCTAssertEqual(muc.conNhan(ngay(30, full: 20, den6h: 10), thuong: 500_000, ung: 0), 10_500_000)
        // Giữa tháng: mới có 2 ngày đến 6h.
        XCTAssertEqual(muc.conNhan(ngay(31, full: 0, den6h: 2), thuong: 500_000, ung: 0), 887_097)
    }

    /// Bảng lương nhét lúc build (GitHub Secret). Thiếu / hỏng thì không có mức nào, không đoán số.
    func test_bangLuong_docBase64_thieuHoacHongThiKhongCoMuc() {
        let json = #"{"An":{"luong":5000000,"full":12000000,"den6h":6000000},"*":{"luong":4000000}}"#
        let bang = BangLuong.doc(Data(json.utf8).base64EncodedString())
        XCTAssertEqual(BangLuong.cua("An", trong: bang)?.linhDong, muc)
        XCTAssertEqual(BangLuong.cua("An", trong: bang)?.luong, 5_000_000)
        XCTAssertEqual(BangLuong.cua("Bình", trong: bang)?.luong, 4_000_000)
        XCTAssertNil(BangLuong.cua("Bình", trong: bang)?.linhDong, "không có mức theo ca thì không lấy tạm lương cố định")
        for hong in [nil, "", "khong phai base64!", Data("{".utf8).base64EncodedString(), Data(#"{"An":{"luong":"x"}}"#.utf8).base64EncodedString()] {
            XCTAssertNil(BangLuong.cua("An", trong: BangLuong.doc(hong)))
        }
    }

    /// Hai dòng cách tính cộng lại đúng số Lương, kể cả lúc làm tròn lệch 1đ.
    func test_cachTinh_congLaiDungLuong_caKhongCoNgayThiBo() {
        let d = ngay(31, full: 3, den6h: 1)
        XCTAssertEqual(muc.luong(d), 1_354_839)
        XCTAssertEqual(muc.cachTinh(d).map(\.tien), [1_161_290, 193_549])
        XCTAssertEqual(muc.cachTinh(d).map(\.chu), ["Full: 3 × 12.000.000đ ÷ 31", "Đến 6h: 1 × 6.000.000đ ÷ 31"])
        for n in 28...31 {
            for f in 0...n {
                let x = ngay(n, full: f, den6h: n - f)
                XCTAssertEqual(muc.cachTinh(x).map(\.tien).reduce(0, +), muc.luong(x))
            }
        }
        XCTAssertEqual(muc.cachTinh(ngay(31, full: 0, den6h: 2)).map(\.ten), ["Đến 6h"])
        XCTAssertTrue(muc.cachTinh(ngay(31, full: 0, den6h: 0)).isEmpty)
    }

    func test_chuHien() {
        XCTAssertEqual(ngay(31, full: 12, den6h: 5).moTaNgay, "12 ngày full · 5 ngày đến 6h")
        XCTAssertEqual(ngay(31, full: 0, den6h: 2).moTaNgay, "2 ngày đến 6h")
        XCTAssertEqual(ngay(31, full: 1, den6h: 0).moTaNgay, "1 ngày full")
        XCTAssertNil(ngay(31, full: 0, den6h: 0).moTaNgay)
        XCTAssertNil(ngay(31, full: 1, den6h: 1).nhacChonCa)
        XCTAssertEqual(ngay(31, full: 1, den6h: 1, chuaRo: 1).nhacChonCa, "1 ngày chưa chọn ca")
    }

    /// Máy chủ cũ / người không làm linh động / tháng 12: không có linhDong → app tính như trước.
    func test_docLuong_coVaKhongCoLinhDong() throws {
        func doc(_ them: String) throws -> LuongShipperDto {
            try JSONDecoder().decode(LuongShipperDto.self, from: Data(#"{"doanhThuShip":0,"chiXang":0,"chiUng":0\#(them)}"#.utf8))
        }
        XCTAssertNil(try doc("").linhDong)
        XCTAssertNil(try doc(#","linhDong":null"#).linhDong)
        XCTAssertEqual(try doc(#","linhDong":{"soNgayThang":31,"soNgayFull":1,"soNgayDen6h":2,"soNgayNghi":3,"soNgayChuaRoCa":4}"#).linhDong,
                       ngay(31, full: 1, den6h: 2, nghi: 3, chuaRo: 4))
    }
}
