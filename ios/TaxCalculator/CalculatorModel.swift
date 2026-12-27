import Foundation
import Observation
import TaxEngine

/// Holds the form inputs and recomputes the estimate whenever they change.
/// Mirrors hooks/useTaxCalculator.ts in the web app.
@Observable
final class CalculatorModel {
    var inputs = TaxInputs() {
        didSet {
            guard inputs != oldValue else { return }
            // Hidden or out-of-date values never count (TaxEngine's normalized(), shared with the web)
            let normalized = inputs.normalized()
            // Assigning again re-enters didSet, which then recalculates
            if normalized != inputs { inputs = normalized } else { recalculate() }
        }
    }

    private(set) var result: TaxCalculationResult?
    private(set) var iraRecommendation: IRARecommendation?
    private(set) var spouseIRARecommendation: IRARecommendation?

    var yearData: TaxYearData { getTaxYearData(inputs.year) }
    var isJoint: Bool { inputs.filingStatus == .marriedJointly }

    /// Contribution limits for the current ages, HSA coverage, last year's pay and year
    var limits: ContributionLimits { contributionLimits(inputs) }

    /// A 401(k) comes out of your own pay
    var hasOwnWages: Bool { inputs.grossIncome - (isJoint ? inputs.spouseWages : 0) > 0 }
    /// An IRA needs pay from work: pensions and Social Security don't count
    var hasCompensation: Bool { iraCompensation(inputs) > 0 }

    /// Where taxable income sits in its bracket, for the bracket meter
    var bracketPositionInfo: BracketPositionInfo? {
        guard let result else { return nil }
        return bracketPosition(taxableIncome: result.taxableIncome, filingStatus: inputs.filingStatus, year: inputs.year)
    }

    /// Slider stop at the contribution that drops taxable income to the top of the next
    /// lower bracket. Pre-tax money lowers taxable income dollar for dollar, so taxable
    /// income with nothing contributed here is today's plus this contribution.
    /// Mirrors bracketStop in components/InputSection.tsx.
    func bracketStops(current: Double, limit: Double, eligible: Bool = true) -> [SliderStop] {
        guard eligible, let result, result.taxableIncome > 0 else { return [] }
        let withoutIt = result.taxableIncome + current
        let pos = bracketPosition(taxableIncome: withoutIt, filingStatus: inputs.filingStatus, year: inputs.year)
        guard let previous = pos.previousRatePercent else { return [] }
        let amount = (withoutIt - pos.lower).rounded(.up)
        return amount > 0 && amount < limit ? [SliderStop(value: amount, label: "\(previous)% bracket")] : []
    }

    var bracketBreakdown: [TaxBracketBreakdown] {
        guard let result else { return [] }
        return calculateTaxBracketBreakdown(
            taxableIncome: result.taxableIncome,
            filingStatus: inputs.filingStatus,
            year: inputs.year
        )
    }

    var californiaBreakdown: [TaxBracketBreakdown] {
        guard let ca = result?.stateTax else { return [] }
        return californiaBracketBreakdown(year: inputs.year, filingStatus: inputs.filingStatus, taxable: ca.taxableIncome)
    }

    /// Where entries are kept between launches; nil keeps nothing (previews, screenshot launches)
    @ObservationIgnored private var store: InputStore?

    init(store: InputStore? = nil) {
        self.store = store
        if let saved = store?.load() { inputs = saved }
        #if DEBUG
        // For reproducible screenshots: launch with `-prefillInputs '{"year":2026,...}'`
        // (same JSON shape as fixtures/tax-cases.json inputs)
        // (Read raw arguments: UserDefaults would parse a "{...}" value as a plist dictionary.)
        let args = ProcessInfo.processInfo.arguments
        if let flag = args.firstIndex(of: "-prefillInputs"), flag + 1 < args.count,
           let decoded = try? JSONDecoder().decode(TaxInputs.self, from: Data(args[flag + 1].utf8)) {
            inputs = decoded.normalized()
            self.store = nil
        }
        #endif
        recalculate()
    }

    /// Called when the app leaves the screen. A failed save only costs retyping, so it isn't reported.
    func save() { try? store?.save(inputs) }

    /// Clears the form and the saved copy right away
    func reset() {
        inputs = TaxInputs()
        save()
    }

    private func recalculate() {
        guard inputs.grossIncome + inputs.pensionIncome + inputs.socialSecurityBenefits > 0 else {
            result = nil
            iraRecommendation = nil
            spouseIRARecommendation = nil
            return
        }
        let r = calculateTax(inputs)
        result = r
        iraRecommendation = calculateIRARecommendation(inputs: inputs, result: r)
        spouseIRARecommendation = calculateIRARecommendation(inputs: inputs, result: r, forSpouse: true)
    }
}
