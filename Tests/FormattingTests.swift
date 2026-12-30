import XCTest
@testable import AppNhanVienIOS

final class FormattingTests: XCTestCase {
    func testMoneyDungDauChamNhom() {
        XCTAssertEqual(HoaDonFormatting.money(1500), "1.500đ")
        XCTAssertEqual(HoaDonFormatting.money(1234567), "1.234.567đ")
        XCTAssertEqual(HoaDonFormatting.money(0), "0đ")
    }

    func testMatchesSearchBoDauVaHoaThuong() {
        XCTAssertTrue("Cà Phê Đen".matchesSearch("ca phe"))
        XCTAssertFalse("Cà Phê Đen".matchesSearch("ca phe", diacriticInsensitive: false))
        XCTAssertTrue("Trà Xanh".matchesSearch(""))
    }

    /// Giờ dưới icon thẻ (31/12/2026): có/không phần nghìn giây đều đọc được; rỗng/sai → "--:--".
    func testTimeGioPhut() {
        XCTAssertEqual(HoaDonFormatting.time("2026-12-31T07:05:00"), "07:05")
        XCTAssertEqual(HoaDonFormatting.time("2026-12-31T21:30:15.123"), "21:30")
        XCTAssertEqual(HoaDonFormatting.time(nil), "--:--")
        XCTAssertEqual(HoaDonFormatting.time("abc"), "--:--")
    }

    func testAnyMatchesSearchBoQuaNil() {
        XCTAssertTrue(anyMatchesSearch("cat", "Đường cát", nil))
        XCTAssertFalse(anyMatchesSearch("sữa", "Đường cát", nil))
    }
}
