import XCTest
@testable import TaxEngine

/// Cases shared with the TypeScript engine: fixtures/tax-cases.json at the repo root
/// (run there with `npm test`).
private struct Fixture: Decodable {
    struct Case: Decodable {
        let name: String
        let inputs: TaxInputs
        let expected: [String: Double]
    }
    struct RothCase: Decodable {
        let name: String
        let magi: Double
        let filingStatus: FilingStatus
        let year: TaxYear
        let isEligibleForCatchUp: Bool
        let expectedAllowed: Double
        let expectedEligible: Bool
    }
    struct CATaxTable: Decodable { let rows: [[Double]] }
    struct CAScheduleCases: Decodable {
        struct Case: Decodable {
            let year: TaxYear
            let filingStatus: FilingStatus
            let taxableIncome: Double
            let expectedTax: Double
        }
        let cases: [Case]
    }
    /// A field's expected value: a number, true/false, or text (an age group)
    enum Value: Decodable, Equatable, CustomStringConvertible {
        case number(Double), bool(Bool), text(String)
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let b = try? c.decode(Bool.self) { self = .bool(b) }
            else if let d = try? c.decode(Double.self) { self = .number(d) }
            else { self = .text(try c.decode(String.self)) }
        }
        var description: String {
            switch self {
            case .number(let d): return String(d)
            case .bool(let b): return String(b)
            case .text(let s): return s
            }
        }
    }
    struct FieldCase: Decodable {
        let name: String
        let inputs: TaxInputs
        let expected: [String: Value]
    }
    let cases: [Case]
    let limitCases: [FieldCase]
    let normalizeCases: [FieldCase]
    let rothCases: [RothCase]
    let caTaxTable2025: CATaxTable
    let caScheduleCases: CAScheduleCases
}

final class SharedFixtureTests: XCTestCase {
    private func loadFixture() throws -> Fixture {
        // ios/TaxEngine/Tests/TaxEngineTests/<this file> → repo root
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let url = repoRoot.appendingPathComponent("fixtures/tax-cases.json")
        return try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
    }

    func testSharedFixtureCases() throws {
        let fixture = try loadFixture()
        XCTAssertGreaterThanOrEqual(fixture.cases.count, 10)

        for c in fixture.cases {
            let result = calculateTax(c.inputs)
            let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(result)) as! [String: Any]

            for (key, expected) in c.expected {
                // "stateTax.incomeTax" reads a nested field
                var value: Any? = encoded
                for part in key.split(separator: ".") { value = (value as? [String: Any])?[String(part)] }
                guard let actual = (value as? NSNumber)?.doubleValue else {
                    XCTFail("\(c.name): result has no numeric field \(key)")
                    continue
                }
                XCTAssertEqual(actual, expected, accuracy: 0.005, "\(c.name): \(key)")
            }

            let breakdown = calculateTaxBracketBreakdown(
                taxableIncome: result.taxableIncome,
                filingStatus: c.inputs.filingStatus,
                year: c.inputs.year
            )
            let sum = breakdown.reduce(0) { $0 + $1.taxInBracket }
            XCTAssertEqual(sum, result.taxBeforeCredits, accuracy: 0.01, "\(c.name): bracket breakdown sum")
        }
    }

    /// The fields of an encoded value, read back as fixture values
    private func fields<T: Encodable>(_ value: T) throws -> [String: Fixture.Value] {
        try JSONDecoder().decode([String: Fixture.Value].self, from: JSONEncoder().encode(value))
    }

    private func check(_ actual: [String: Fixture.Value], _ c: Fixture.FieldCase) {
        for (key, expected) in c.expected {
            guard let value = actual[key] else {
                XCTFail("\(c.name): no field \(key)")
                continue
            }
            if case .number(let e) = expected, case .number(let a) = value {
                XCTAssertEqual(a, e, accuracy: 0.005, "\(c.name): \(key)")
            } else {
                XCTAssertEqual(value, expected, "\(c.name): \(key)")
            }
        }
    }

    func testSharedLimitCases() throws {
        let fixture = try loadFixture()
        XCTAssertFalse(fixture.limitCases.isEmpty)
        for c in fixture.limitCases {
            check(try fields(contributionLimits(c.inputs)), c)
        }
    }

    func testSharedCleanUpCases() throws {
        let fixture = try loadFixture()
        XCTAssertFalse(fixture.normalizeCases.isEmpty)
        for c in fixture.normalizeCases {
            let cleaned = c.inputs.normalized()
            check(try fields(cleaned), c)
            XCTAssertEqual(cleaned.normalized(), cleaned, "\(c.name): cleaning twice changes nothing")
        }
    }

    func testCaliforniaTaxTable2025() throws {
        let fixture = try loadFixture()
        let ca = californiaData(.y2025)
        let columns: [(FilingStatus, Int)] = [(.single, 2), (.marriedSeparately, 2), (.marriedJointly, 3), (.headOfHousehold, 4)]
        XCTAssertGreaterThan(fixture.caTaxTable2025.rows.count, 50)
        for row in fixture.caTaxTable2025.rows {
            for (status, col) in columns {
                let std = status == .marriedJointly || status == .headOfHousehold ? ca.standardDeductionJoint : ca.standardDeductionSingle
                for taxable in [row[0], ((row[0] + row[1]) / 2).rounded(.down), row[1]] {
                    var inputs = TaxInputs()
                    inputs.year = .y2025
                    inputs.filingStatus = status
                    inputs.state = .CA
                    let r = calculateStateTax(inputs, federalAgi: taxable + std, payrollWages: 0)!
                    XCTAssertEqual(r.taxBeforeCredits, row[col], "\(status) taxable \(taxable)")
                }
            }
        }
    }

    func testCaliforniaScheduleBases() throws {
        for c in try loadFixture().caScheduleCases.cases {
            XCTAssertEqual(californiaScheduleTax(year: c.year, filingStatus: c.filingStatus, taxable: c.taxableIncome),
                           c.expectedTax, accuracy: 0.005, "\(c.year) \(c.filingStatus) \(c.taxableIncome)")
        }
    }

    func testSharedRothCases() throws {
        let fixture = try loadFixture()
        XCTAssertFalse(fixture.rothCases.isEmpty)
        for c in fixture.rothCases {
            let r = checkRothIRAEligibility(magi: c.magi, filingStatus: c.filingStatus, year: c.year, isEligibleForCatchUp: c.isEligibleForCatchUp)
            let allowed = r.isEligible ? (r.allowedContribution ?? r.maxContribution) : 0
            XCTAssertEqual(r.isEligible, c.expectedEligible, c.name)
            XCTAssertEqual(allowed, c.expectedAllowed, accuracy: 0.005, c.name)
        }
    }
}

final class TaxEngineTests: XCTestCase {
    private func inputs(_ configure: (inout TaxInputs) -> Void) -> TaxInputs {
        var i = TaxInputs()
        i.year = .y2025 // these unit tests use the 2025 figures; configure may override
        configure(&i)
        return i
    }

    func testSingle100k2025() {
        let r = calculateTax(inputs { $0.grossIncome = 100_000 })
        XCTAssertEqual(r.taxObligation, 13_449, accuracy: 0.005)
        XCTAssertEqual(r.bracketInfo.rateName, "22%")
        XCTAssertEqual(r.payrollTax, 7_650, accuracy: 0.005)
        XCTAssertEqual(r.takeHomePay, 78_901, accuracy: 0.005) // 100,000 − 13,449 − 7,650
    }

    func testFractionalTaxableIncome() {
        let bracket = findTaxBracket(taxableIncome: 11_925.50, filingStatus: .single, year: .y2025)
        XCTAssertEqual(bracket.rate, 0.12)
        XCTAssertEqual(bracket.tax(on: 11_925.50), 1_192.56, accuracy: 0.005)
    }

    func testMarriedJoint2026TwoChildren() {
        let i = inputs {
            $0.year = .y2026
            $0.filingStatus = .marriedJointly
            $0.grossIncome = 150_000
            $0.numChildren = 2
        }
        XCTAssertEqual(calculateTax(i).taxObligation, 10_940, accuracy: 0.005)
    }

    func testChildCreditPhaseOut() {
        let r = calculateTax(inputs { $0.grossIncome = 215_750; $0.numChildren = 1 })
        XCTAssertEqual(r.dependentCredit, 1_400, accuracy: 0.005)
    }

    func testSenior65Plus() {
        XCTAssertEqual(calculateTax(inputs { $0.grossIncome = 85_000; $0.ageGroup = .age65Plus }).taxObligation, 8_521, accuracy: 0.005)
        let joint = inputs {
            $0.year = .y2026
            $0.filingStatus = .marriedJointly
            $0.grossIncome = 100_000
            $0.ageGroup = .age65Plus
            $0.spouseAgeGroup = .age65Plus
        }
        XCTAssertEqual(calculateTax(joint).taxObligation, 5_804, accuracy: 0.005)
    }

    func testStudentLoanPhaseOut() {
        let r = calculateTax(inputs { $0.grossIncome = 92_500; $0.studentLoanInterest = 3_000 })
        XCTAssertEqual(r.taxObligation, 11_524, accuracy: 0.005)
        XCTAssertEqual(r.studentLoanDeduction, 1_250, accuracy: 0.005)
    }

    func testSpouse401k() {
        let r = calculateTax(inputs {
            $0.filingStatus = .marriedJointly
            $0.grossIncome = 150_000
            $0.spouseRetirementContributions = 10_000
        })
        XCTAssertEqual(r.taxObligation, 13_698, accuracy: 0.005)
    }

    func testIRADeductibility() {
        let nonDeductible = calculateTax(inputs { $0.grossIncome = 100_000; $0.iraContributions = 7_000; $0.isNonDeductibleIRA = true })
        XCTAssertEqual(nonDeductible.taxObligation, 13_449, accuracy: 0.005)
        let deductible = calculateTax(inputs { $0.grossIncome = 100_000; $0.iraContributions = 7_000 })
        XCTAssertEqual(deductible.taxObligation, 11_909, accuracy: 0.005)
    }

    func testIRAPartialDeductionRoundsUpToTen() {
        // Covered single filer halfway through the 2025 $79k–$89k phase-out: 7,000 × 0.5 = 3,500
        let info = calculateTraditionalIRADeductible(
            magi: 84_000, filingStatus: .single, isCoveredByEmployerPlan: true,
            isSpouseCoveredByEmployerPlan: false, iraContribution: 7_000, year: .y2025
        )
        XCTAssertTrue(info.isPartiallyDeductible)
        XCTAssertEqual(info.deductibleAmount, 3_500)

        let rounded = calculateTraditionalIRADeductible(
            magi: 84_001, filingStatus: .single, isCoveredByEmployerPlan: true,
            isSpouseCoveredByEmployerPlan: false, iraContribution: 7_000, year: .y2025
        )
        XCTAssertEqual(rounded.deductibleAmount, 3_500) // 3,499.30 → 3,500
    }

    func testIRARecommendationsSplitTradAndRoth() {
        let rec = calculateIRAContributionRecommendations(
            magi: 84_000, filingStatus: .single, isCoveredByEmployerPlan: true,
            isSpouseCoveredByEmployerPlan: false, year: .y2025, isEligibleForCatchUp: false
        )
        XCTAssertEqual(rec.recommendedTrad, 3_500)
        XCTAssertEqual(rec.recommendedRoth, 3_500)
        XCTAssertTrue(rec.rothEligible)
    }

    func testIRAMarriedSeparateSpouseCoveredUsesZeroToTenK() {
        // Pub 590-A Table 1-3: not covered, spouse covered, filing separately → $0–$10,000
        let info = calculateTraditionalIRADeductible(
            magi: 60_000, filingStatus: .marriedSeparately, isCoveredByEmployerPlan: false,
            isSpouseCoveredByEmployerPlan: true, iraContribution: 7_500, year: .y2026
        )
        XCTAssertTrue(info.isNonDeductible)
        XCTAssertEqual(info.deductibleAmount, 0)
    }

    func testIRASplitCoaching() {
        let rec = calculateIRAContributionRecommendations(
            magi: 86_000, filingStatus: .single, isCoveredByEmployerPlan: true,
            isSpouseCoveredByEmployerPlan: false, year: .y2026, isEligibleForCatchUp: false
        )
        XCTAssertEqual(rec.recommendedTrad, 3_750)
        XCTAssertEqual(rec.recommendedRoth, 3_750)
        let dec2026 = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 2))!
        let steps = iraCoaching(rec, year: .y2026, estimatedTaxSavings: 900, today: dec2026)
        XCTAssertTrue(steps[0].hasPrefix("Split it: put $3,750 in a Traditional IRA"), steps[0])
        XCTAssertEqual(steps.last!, "You have until April 15, 2027 to contribute for 2026 (extensions don't add time).")
        let passed = iraCoaching(rec, year: .y2025, estimatedTaxSavings: 0, today: dec2026)
        XCTAssertEqual(passed.last!, "The deadline to contribute for 2025 was April 15, 2026, so this shows what 2025 allowed.")
    }

    // Independent copy of the IRS rules (Pub 590-A Worksheets 1-2 and 2-2, IRC §219(g), §408A(c)),
    // with dollar figures typed from the IRS releases rather than read from TaxYearData.
    private struct IRSFigures { let limit, catchUp: Double; let tradSingle, tradJoint, tradSpouse, rothSingle, rothJoint: (Double, Double) }
    private let irs: [TaxYear: IRSFigures] = [
        .y2025: IRSFigures(limit: 7000, catchUp: 1000, tradSingle: (79000, 89000), tradJoint: (126000, 146000), tradSpouse: (236000, 246000), rothSingle: (150000, 165000), rothJoint: (236000, 246000)),
        .y2026: IRSFigures(limit: 7500, catchUp: 1100, tradSingle: (81000, 91000), tradJoint: (129000, 149000), tradSpouse: (242000, 252000), rothSingle: (153000, 168000), rothJoint: (242000, 252000)),
        .y2027: IRSFigures(limit: 7500, catchUp: 1100, tradSingle: (83000, 93000), tradJoint: (133000, 153000), tradSpouse: (250000, 260000), rothSingle: (158000, 173000), rothJoint: (250000, 260000)),
    ]
    private func irsRound(_ x: Double) -> Double {
        let r = (((x * 100).rounded() / 100) / 10).rounded(.up) * 10
        return r > 0 && r < 200 ? 200 : r
    }
    private func worksheet1_2(_ f: IRSFigures, _ status: FilingStatus, you: Bool, spouse: Bool, magi: Double, limit: Double, comp: Double) -> Double {
        var range: (Double, Double)?
        switch status {
        case .single, .headOfHousehold: range = you ? f.tradSingle : nil
        case .marriedJointly: range = you ? f.tradJoint : spouse ? f.tradSpouse : nil
        case .marriedSeparately: range = (you || spouse) ? (0, 10000) : nil
        }
        guard let (start, end) = range else { return min(limit, comp) }
        if magi >= end { return 0 }
        let line3 = end - magi
        if line3 >= end - start { return min(limit, comp) }
        return min(irsRound(line3 * limit / (end - start)), comp, limit)
    }
    private func worksheet2_2(_ f: IRSFigures, _ status: FilingStatus, magi: Double, limit: Double, comp: Double) -> Double {
        let (start, end) = status == .marriedJointly ? f.rothJoint : status == .marriedSeparately ? (0, 10000) : f.rothSingle
        let line6 = min(limit, comp)
        if magi >= end { return 0 }
        let line3 = magi - start
        if line3 <= 0 { return line6 }
        return min(line6, irsRound(line6 - min(1, line3 / (end - start)) * line6))
    }

    func testIRARecommendationsFollowIRSWorksheets() {
        let jan2026 = Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        var checked = 0
        for year in TaxYear.allCases {
            let f = irs[year]!
            for status in FilingStatus.allCases {
                for you in [false, true] { for spouse in [false, true] { for catchUp in [false, true] {
                    let limit = f.limit + (catchUp ? f.catchUp : 0)
                    for comp in [Double.infinity, 0, 150, 3_800, 7_200, 100_000] {
                        for magi in stride(from: 0.0, through: 300_000, by: 250) {
                            let rec = calculateIRAContributionRecommendations(
                                magi: magi, filingStatus: status, isCoveredByEmployerPlan: you,
                                isSpouseCoveredByEmployerPlan: spouse, year: year, isEligibleForCatchUp: catchUp, compensation: comp)
                            let base = min(limit, comp)
                            let trad = worksheet1_2(f, status, you: you, spouse: spouse, magi: magi, limit: limit, comp: comp)
                            let rothRoom = worksheet2_2(f, status, magi: magi, limit: limit, comp: comp)
                            let ctx = "\(year) \(status) you=\(you) spouse=\(spouse) catchUp=\(catchUp) comp=\(comp) magi=\(magi)"
                            XCTAssertEqual(rec.globalLimit, base, ctx)
                            XCTAssertEqual(rec.recommendedTrad, trad, "Traditional: \(ctx)")
                            XCTAssertEqual(rec.rothAllowed, rothRoom, "Roth room: \(ctx)")
                            XCTAssertEqual(rec.recommendedRoth, min(rothRoom, base - trad), "Roth: \(ctx)")
                            let steps = iraCoaching(rec, year: year, estimatedTaxSavings: 0, today: jan2026).joined(separator: " ")
                            if trad == 0 { XCTAssertFalse(steps.contains("deductible.") || steps.contains("the part you can deduct"), "claims a deduction: \(ctx)") }
                            if rothRoom == 0 { XCTAssertFalse(steps.contains("in a Roth IRA") || steps.contains("Roth IRA can take") || steps.contains("Roth IRA is also open"), "direct Roth past the limit: \(ctx)") }
                            checked += 1
                        }
                    }
                } } }
            }
        }
        XCTAssertGreaterThan(checked, 690_000)
    }

    func testPub590AExamples() {
        // Example 1: the Pub prints $6,825, but IRC §219(g)(2)(C) rounds the $175 reduction down to $170
        XCTAssertEqual(calculateTraditionalIRADeductible(magi: 126_500, filingStatus: .marriedJointly, isCoveredByEmployerPlan: true,
                                                         isSpouseCoveredByEmployerPlan: false, iraContribution: 7_000, year: .y2025).deductibleAmount, 6_830)
        XCTAssertEqual(calculateTraditionalIRADeductible(magi: 126_500, filingStatus: .marriedJointly, isCoveredByEmployerPlan: false,
                                                         isSpouseCoveredByEmployerPlan: true, iraContribution: 7_000, year: .y2025).deductibleAmount, 7_000)
        // Example 2: covered spouse $0, non-covered spouse $5,250
        XCTAssertEqual(calculateTraditionalIRADeductible(magi: 238_500, filingStatus: .marriedJointly, isCoveredByEmployerPlan: false,
                                                         isSpouseCoveredByEmployerPlan: true, iraContribution: 7_000, year: .y2025).deductibleAmount, 5_250)
        // Worksheet 2-2 example: single, MAGI $151,000 → $6,540
        XCTAssertEqual(checkRothIRAEligibility(magi: 151_000, filingStatus: .single, year: .y2025).allowedContribution, 6_540)
        // Line 6: pay under the limit is what gets reduced
        XCTAssertEqual(checkRothIRAEligibility(magi: 160_500, filingStatus: .single, year: .y2026, compensation: 4_000).allowedContribution, 2_000)
    }

    func testIRACappedAtCompensation() {
        let r = calculateTax(inputs { $0.grossIncome = 3_000; $0.iraContributions = 7_500 })
        XCTAssertEqual(r.iraDeduction, 3_000)
        let rec = calculateIRAContributionRecommendations(
            magi: 4_000, filingStatus: .single, isCoveredByEmployerPlan: false,
            isSpouseCoveredByEmployerPlan: false, year: .y2026, isEligibleForCatchUp: false, compensation: 4_000
        )
        XCTAssertEqual(rec.recommendedTrad, 4_000)
        XCTAssertEqual(rec.recommendedRoth, 0)
    }

    func testBracketBreakdownSumsToTotalTax() {
        for year in TaxYear.allCases {
            for status in FilingStatus.allCases {
                for income in stride(from: 0.0, through: 1_000_000, by: 12_345.67) {
                    let r = calculateTax(inputs { $0.year = year; $0.filingStatus = status; $0.grossIncome = income })
                    let sum = calculateTaxBracketBreakdown(taxableIncome: r.taxableIncome, filingStatus: status, year: year)
                        .reduce(0) { $0 + $1.taxInBracket }
                    XCTAssertEqual(sum, r.taxBeforeCredits, accuracy: 0.01, "\(year) \(status) \(income)")
                }
            }
        }
    }

    func testSavingsTipsRecomputeTheReturn() {
        let r = calculateTax(inputs { $0.grossIncome = 100_000 })
        XCTAssertEqual(r.potentialSavings401k?.taxSavings ?? 0, 220, accuracy: 0.005)
        XCTAssertEqual(r.maxAdditional401k, 23_500)
    }

    func testRefundableChildCreditReducesNetTax() {
        let r = calculateTax(inputs {
            $0.year = .y2026
            $0.filingStatus = .headOfHousehold
            $0.grossIncome = 30_000
            $0.numChildren = 2
        })
        XCTAssertEqual(r.taxObligation, 0, accuracy: 0.005)
        XCTAssertEqual(r.refundableChildCredit, 3_400, accuracy: 0.005)
        XCTAssertEqual(r.netIncomeTax, -3_400, accuracy: 0.005)
        XCTAssertLessThan(r.effectiveRate, 0)
    }

    func testPayrollTaxOnlyForJointSpouseWages() {
        // spouseWages is ignored unless filing jointly
        let single = calculatePayrollTax(inputs { $0.year = .y2026; $0.grossIncome = 300_000; $0.spouseWages = 150_000 })
        XCTAssertEqual(single.socialSecurityTax, 11_439, accuracy: 0.005)
    }

    func testDefaultsTo2026() {
        XCTAssertEqual(TaxInputs().year, .y2026)
        XCTAssertEqual(getCurrentTaxYear(), .y2026)
    }

    func testBracketTablesAreConsistent() {
        for year in TaxYear.allCases {
            for status in FilingStatus.allCases {
                var taxBelow = 0.0
                var previousMax = 0.0
                for (i, b) in getTaxYearData(year).brackets[status].enumerated() {
                    XCTAssertEqual(b.base, taxBelow, accuracy: 0.001, "\(year) \(status) bracket \(i)")
                    if b.max.isFinite { taxBelow += (b.max - previousMax) * b.rate }
                    previousMax = b.max
                }
            }
        }
    }

    func testFormatting() {
        XCTAssertEqual(formatMoney(13_449.4), "$13,449")
        XCTAssertEqual(formatMoney(2.5), "$3")
        XCTAssertEqual(formatCurrency(1_192.56), "$1,192.56")
        XCTAssertEqual(formatPercentage(13.449), "13.4%")
    }

    func testCaliforniaBracketBreakdownAddsUp() {
        for year in TaxYear.allCases {
            for status in FilingStatus.allCases {
                for taxable in [0.0, 30, 11079, 50000, 99999, 150000, 400000, 800000, 2_000_000] {
                    let rows = californiaBracketBreakdown(year: year, filingStatus: status, taxable: taxable)
                    let total = rows.reduce(0) { $0 + $1.taxInBracket }
                    XCTAssertEqual(total, californiaScheduleTax(year: year, filingStatus: status, taxable: taxable), accuracy: 0.05, "\(year) \(status) \(taxable)")
                    XCTAssertEqual(rows.filter(\.isActive).count, 1)
                    XCTAssertEqual(rows.reduce(0) { $0 + $1.incomeInBracket }, taxable, accuracy: 0.001)
                }
            }
        }
    }
}
