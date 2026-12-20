import Testing
@testable import SipCore

/// SP-3: the deterministic parser must reach 95% exact match on this fixed phrase set (60 phrases).
@Suite struct AskSipTests {
    typealias I = AskSipParser.Item
    static let phrases: [(String, [I])] = [
        ("a glass of water", [I(kind: .water, volumeML: 250)]),
        ("two glasses of water", Array(repeating: I(kind: .water, volumeML: 250), count: 2)),
        ("500 ml water", [I(kind: .water, volumeML: 500)]),
        ("500ml of water", [I(kind: .water, volumeML: 500)]),
        ("a bottle of water", [I(kind: .water, volumeML: 500)]),
        ("a coffee", [I(kind: .coffee, volumeML: 180)]),
        ("two coffees", Array(repeating: I(kind: .coffee, volumeML: 180), count: 2)),
        ("a cup of tea", [I(kind: .tea, volumeML: 240)]),
        ("tea", [I(kind: .tea, volumeML: 240)]),
        ("a mug of tea", [I(kind: .tea, volumeML: 300)]),
        ("a can of soda", [I(kind: .softDrink, volumeML: 330)]),
        ("a can of sparkling water", [I(kind: .sparkling, volumeML: 330)]),
        ("330 ml sparkling", [I(kind: .sparkling, volumeML: 330)]),
        ("a glass of milk", [I(kind: .milk, volumeML: 250)]),
        ("a glass of juice", [I(kind: .juice, volumeML: 250)]),
        ("orange juice", [I(kind: .juice, volumeML: 200)]),
        ("a latte", [I(kind: .coffee, volumeML: 180)]),
        ("an espresso", [I(kind: .coffee, volumeML: 180)]),
        ("a beer", [I(kind: .alcohol, volumeML: 150)]),
        ("a pint of beer", [I(kind: .alcohol, volumeML: 470)]),
        ("a glass of wine", [I(kind: .alcohol, volumeML: 250)]),
        ("coconut water", [I(kind: .coconutWater, volumeML: 330)]),
        ("1 litre of water", [I(kind: .water, volumeML: 1_000)]),
        ("1.5 l water", [I(kind: .water, volumeML: 1_500)]),
        ("12 oz water", [I(kind: .water, volumeML: 355)]),
        ("a big bottle of water", [I(kind: .water, volumeML: 750)]),
        ("a small bottle of water", [I(kind: .water, volumeML: 330)]),
        ("half a bottle of water", [I(kind: .water, volumeML: 250)]),
        ("a coffee and a glass of water", [I(kind: .coffee, volumeML: 180), I(kind: .water, volumeML: 250)]),
        ("two coffees and a 500 ml bottle of water", [I(kind: .coffee, volumeML: 180), I(kind: .coffee, volumeML: 180), I(kind: .water, volumeML: 500)]),
        ("tea with lunch", [I(kind: .tea, volumeML: 240)]),
        ("a glass of water, a coffee", [I(kind: .water, volumeML: 250), I(kind: .coffee, volumeML: 180)]),
        ("water", [I(kind: .water, volumeML: 250)]),
        ("I had a glass of water", [I(kind: .water, volumeML: 250)]),
        ("I drank 400 ml of water", [I(kind: .water, volumeML: 400)]),
        ("just had a cup of coffee", [I(kind: .coffee, volumeML: 240)]),
        ("three glasses of water", Array(repeating: I(kind: .water, volumeML: 250), count: 3)),
        ("a smoothie", [I(kind: .juice, volumeML: 200)]),
        ("a lemonade", [I(kind: .softDrink, volumeML: 330)]),
        ("a cola", [I(kind: .softDrink, volumeML: 330)]),
        ("green tea", [I(kind: .tea, volumeML: 240)]),
        ("iced tea 500 ml", [I(kind: .tea, volumeML: 500)]),
        ("a cappuccino and a croissant", [I(kind: .coffee, volumeML: 180)]),
        ("250 ml milk", [I(kind: .milk, volumeML: 250)]),
        ("a glass", [I(kind: .water, volumeML: 250)]),
        ("a bottle", [I(kind: .water, volumeML: 500)]),
        ("a sip of water", [I(kind: .water, volumeML: 50)]),
        ("a jug of water", [I(kind: .water, volumeML: 1_000)]),
        ("seltzer", [I(kind: .sparkling, volumeML: 330)]),
        ("a fizzy water", [I(kind: .sparkling, volumeML: 330)]),
        ("2 cups of tea", Array(repeating: I(kind: .tea, volumeML: 240), count: 2)),
        ("a matcha", [I(kind: .tea, volumeML: 240)]),
        ("a cocktail", [I(kind: .alcohol, volumeML: 150)]),
        ("a coffee then a water", [I(kind: .coffee, volumeML: 180), I(kind: .water, volumeML: 250)]),
        ("a mug of coffee", [I(kind: .coffee, volumeML: 300)]),
        ("tea and two glasses of water", [I(kind: .tea, volumeML: 240), I(kind: .water, volumeML: 250), I(kind: .water, volumeML: 250)]),
        ("a can of coke", [I(kind: .softDrink, volumeML: 330)]),
        ("700 ml water after my run", [I(kind: .water, volumeML: 700)]),
        ("a glass of sparkling water", [I(kind: .sparkling, volumeML: 250)]),
        ("one glass of coconut water", [I(kind: .coconutWater, volumeML: 250)]),
    ]

    @Test func accuracyAtLeast95Percent() {
        #expect(Self.phrases.count == 60)
        var misses: [String] = []
        for (text, expected) in Self.phrases {
            if AskSipParser.parse(text) != .log(expected) { misses.append(text) }
        }
        let accuracy = Double(Self.phrases.count - misses.count) / Double(Self.phrases.count)
        #expect(accuracy >= 0.95, "misses: \(misses)")
    }

    @Test func commands() {
        #expect(AskSipParser.parse("Undo last") == .undoLast)
        #expect(AskSipParser.parse("Why a higher goal?") == .whyGoal)
        #expect(AskSipParser.parse("Plan my day") == .planDay)
        #expect(AskSipParser.parse("How much have I had?") == .total)
        #expect(AskSipParser.parse("hello there") == .unknown)
    }
}
