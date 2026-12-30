import Foundation
import Testing
@testable import HammerAndNail

struct ShortNumberFormatterTests {

    @Test func formatsSmallIntegersPlainly() {
        #expect(ShortNumberFormatter.string(0) == "0")
        #expect(ShortNumberFormatter.string(12) == "12")
        #expect(ShortNumberFormatter.string(999) == "999")
    }

    @Test func formatsNamedSuffixesWithBoundedCharacters() {
        #expect(ShortNumberFormatter.string(1_200) == "1.2K")
        #expect(ShortNumberFormatter.string(45_600) == "45.6K")
        #expect(ShortNumberFormatter.string(185_000) == "185K")
        #expect(ShortNumberFormatter.string(2_500_000) == "2.5M")
        #expect(ShortNumberFormatter.string(1_200_000_000) == "1.2B")
        #expect(ShortNumberFormatter.string(3_400_000_000_000) == "3.4T")
    }

    @Test func letterLadderScalesBeyondTrillion() {
        // 1e15 → next tier after T (1e12) is 1e15 → 1aa
        #expect(ShortNumberFormatter.string(1_000_000_000_000_000) == "1aa")
        // 1e18 → 1ab
        #expect(ShortNumberFormatter.string(1_000_000_000_000_000_000) == "1ab")
    }

    @Test func hugeDoublesNeverOverflowOrEmpty() {
        let huge = ShortNumberFormatter.string(1e30)
        #expect(!huge.isEmpty)
        #expect(huge.count <= 8)
        #expect(huge.last?.isLetter == true || huge.contains(where: \.isLetter))

        let bigger = ShortNumberFormatter.string(1e45)
        #expect(!bigger.isEmpty)
        #expect(bigger.count <= 10)
    }

    @Test func ratesAndProgressStayShort() {
        #expect(ShortNumberFormatter.rate(1_150) == "1.15K/s")
        #expect(ShortNumberFormatter.progress(current: 53_349, total: 100_000) == "53.3K/100K")
        #expect(ShortNumberFormatter.progress(current: 53_349, total: 100_000, asPercent: true) == "53%")
    }

    @Test func constructionThemeUsesShortFormatter() {
        #expect(ConstructionTheme.formatBucks(12_500) == ShortNumberFormatter.string(12_500))
        #expect(ConstructionTheme.formatNailsPerSecond(1_150) == ShortNumberFormatter.string(1_150))
    }

    @Test func spokenKeepsFullPrecision() {
        #expect(ShortNumberFormatter.spoken(12_500) == "12,500")
    }
}
