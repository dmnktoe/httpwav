import Testing
@testable import DesignSystem

struct CoverGrainTests {
    @Test func aListKeepsItsGradient() {
        #expect(CoverGrain.drift(for: ["al-1", "al-2"]) == CoverGrain.drift(for: ["al-1", "al-2"]))
    }

    @Test func listsGetDifferentGradients() {
        let drifts = (0..<200).map { CoverGrain.drift(for: ["al-\($0)"]) }
        #expect(Set(drifts).count > 150)
        #expect(drifts.allSatisfy { (0..<2 * Double.pi).contains($0) })
    }
}
