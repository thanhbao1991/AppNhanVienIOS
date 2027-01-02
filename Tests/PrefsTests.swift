import XCTest
@testable import AppNhanVienIOS

final class PrefsTests: XCTestCase {
    override func setUp() { Prefs.clear(); Prefs.manualLogout = false }
    override func tearDown() { Prefs.clear(); Prefs.manualLogout = false }

    func testSaveSessionVaClear() {
        XCTAssertFalse(Prefs.isLoggedIn)
        Prefs.saveSession(token: "t1", refreshToken: "r1", displayName: "Nhân viên A")
        XCTAssertTrue(Prefs.isLoggedIn)
        XCTAssertEqual(Prefs.refreshToken, "r1")
        XCTAssertEqual(Prefs.displayName, "Nhân viên A")
        Prefs.clear()
        XCTAssertFalse(Prefs.isLoggedIn)
    }

    /// Cài đặt theo người đăng nhập (30/12/2026): lưu máy đọc lại đúng, đăng xuất thì bỏ; chưa có thì giữ cách cũ (Nhã).
    func testCauHinhTaiKhoanLuuMayVaClear() {
        XCTAssertEqual(CauHinhTaiKhoan.tenShip, "Nhã")

        Prefs.cauHinh = CauHinhNhanVienDto(tenShip: "Hân", ungNguyenLieuId: "30eb4d57-cf6e-4940-9b3e-aca77b15dcf3",
                                           anTab: ["ThongKe", "ChiTieu"])
        XCTAssertEqual(Prefs.cauHinh?.anTab, ["ThongKe", "ChiTieu"])
        XCTAssertEqual(CauHinhTaiKhoan.tenShip, "Hân")

        Prefs.cauHinh = CauHinhNhanVienDto(tenShip: "Khánh", ungNguyenLieuId: nil, anTab: nil)

        Prefs.clear()
        XCTAssertNil(Prefs.cauHinh)
        XCTAssertEqual(CauHinhTaiKhoan.tenShip, "Nhã")
    }
}
