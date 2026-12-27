import XCTest
@testable import TaxEngine

final class InputStoreTests: XCTestCase {
    private var folder: URL!
    private var file: URL { folder.appending(path: "nested/inputs.json") }

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    private var sample: TaxInputs {
        var i = TaxInputs()
        i.year = .y2027
        i.filingStatus = .marriedJointly
        i.grossIncome = 150_000
        i.spouseWages = 60_000
        i.numChildren = 2
        i.state = .CA
        i.isRenter = true
        return i.normalized()
    }

    func testEntriesComeBack() throws {
        try InputStore(url: file).save(sample)
        XCTAssertEqual(InputStore(url: file).load(), sample)
    }

    func testNothingSavedLoadsNil() {
        XCTAssertNil(InputStore(url: file).load())
    }

    func testDamagedFileLoadsNil() throws {
        let store = InputStore(url: file)
        try store.save(sample)
        try Data("{not json".utf8).write(to: file)
        XCTAssertNil(store.load())
    }

    func testBlankInputsRemoveTheFile() throws {
        let store = InputStore(url: file)
        try store.save(sample)
        try store.save(TaxInputs())
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        XCTAssertNoThrow(try store.clear())
    }

    func testFileStaysOutOfBackupsAfterEverySave() throws {
        let store = InputStore(url: file)
        for _ in 1...2 {
            try store.save(sample)
            let fresh = URL(fileURLWithPath: file.path)
            XCTAssertEqual(try fresh.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
        }
    }
}
