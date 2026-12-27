import Testing
@testable import MacFeature

struct GrainShapeTests {
    @Test func aListKeepsItsShape() {
        #expect(GrainShape(for: ["al-1", "al-2"]) == GrainShape(for: ["al-1", "al-2"]))
    }

    @Test func listsUseEveryForm() {
        let shapes = (0..<200).map { GrainShape(for: ["al-\($0)"]) }
        #expect(Set(shapes.map(\.form)) == Set(0..<GrainShape.forms))
        #expect(shapes.allSatisfy { (0...GrainShape.reach).contains($0.shift) })
    }
}
