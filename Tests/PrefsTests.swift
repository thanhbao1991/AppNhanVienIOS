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

    /// Cài đặt theo người đăng nhập (30/12/2026): lưu máy đọc lại đúng, đăng xuất thì bỏ; chưa có thì giữ cách cũ (Nhã, 10tr).
    func testCauHinhTaiKhoanLuuMayVaClear() {
        XCTAssertEqual(CauHinhTaiKhoan.tenShip, "Nhã")
        XCTAssertEqual(CauHinhTaiKhoan.ungNguyenLieuId, CauHinhTaiKhoan.ungNguyenLieuIdCu)
        XCTAssertEqual(CauHinhTaiKhoan.luongMacDinh, 10_000_000)

        Prefs.cauHinh = CauHinhNhanVienDto(tenShip: "Hân", ungNguyenLieuId: "30eb4d57-cf6e-4940-9b3e-aca77b15dcf3",
                                           anTab: ["ThongKe", "ChiTieu"], luongMacDinh: 7_000_000)
        XCTAssertEqual(Prefs.cauHinh?.anTab, ["ThongKe", "ChiTieu"])
        XCTAssertEqual(CauHinhTaiKhoan.tenShip, "Hân")
        XCTAssertEqual(CauHinhTaiKhoan.ungNguyenLieuId, "30eb4d57-cf6e-4940-9b3e-aca77b15dcf3")
        XCTAssertEqual(CauHinhTaiKhoan.luongMacDinh, 7_000_000)

        // Người đi giao không có mục ứng → không lấy nhầm mục ứng của Nhã.
        Prefs.cauHinh = CauHinhNhanVienDto(tenShip: "Khánh", ungNguyenLieuId: nil, anTab: nil, luongMacDinh: nil)
        XCTAssertNil(CauHinhTaiKhoan.ungNguyenLieuId)
        XCTAssertEqual(CauHinhTaiKhoan.luongMacDinh, 10_000_000)

        Prefs.clear()
        XCTAssertNil(Prefs.cauHinh)
        XCTAssertEqual(CauHinhTaiKhoan.tenShip, "Nhã")
    }
}
