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

    @Test func unitsAreRealNamesAllTheWayUp() {
        #expect(ShortNumberFormatter.string(1_000_000_000_000_000) == "1Qa")
        #expect(ShortNumberFormatter.string(GameNumber.ceiling) == "4Qi")
        #expect(ShortNumberFormatter.string(1.5e21) == "1.5Sx")
        #expect(ShortNumberFormatter.string(1e33) == "1Dc")
        #expect(ShortNumberFormatter.words(GameNumber.ceiling) == "4 quintillion")
        let units = ShortNumberFormatter.units
        #expect(Set(units.map(\.short)).count == units.count && Set(units.map(\.name)).count == units.count)
    }

    @Test func amountsAreNeverRoundedUp() {
        #expect(ShortNumberFormatter.string(999.7) == "999")
        #expect(ShortNumberFormatter.string(999_999) == "999K")
        #expect(ShortNumberFormatter.string(999_999_999_999_999) == "999T")
        #expect(ShortNumberFormatter.string(1_999_999) == "1.99M")
        // Exact values must survive the cut.
        for hundredths in 100...999 {
            let expected = Double(hundredths) / 100
            #expect(Double(ShortNumberFormatter.string(hundredths * 10).dropLast()) == expected)
        }
    }

    @Test func theWalletShowsEveryBuckThenThreeDecimals() {
        #expect(ShortNumberFormatter.wallet(0) == "0")
        #expect(ShortNumberFormatter.wallet(999_999) == "999,999")
        #expect(ShortNumberFormatter.wallet(1_000_000) == "1.000 million")
        #expect(ShortNumberFormatter.wallet(761_234_567_890_123) == "761.234 trillion")
    }

    @Test func hugeDoublesStayReadable() {
        #expect(ShortNumberFormatter.string(1e30) == "1No")
        #expect(ShortNumberFormatter.string(1e36) == "1000Dc")
    }

    @Test func ratesAndProgressStayShort() {
        #expect(ShortNumberFormatter.rate(1_150) == "1.15K/s")
        #expect(ShortNumberFormatter.progress(current: 53_349, total: 100_000) == "53.3K / 100K")
    }

    @Test func constructionThemeUsesShortFormatter() {
        #expect(ConstructionTheme.formatBucks(12_500) == ShortNumberFormatter.string(12_500))
        #expect(ConstructionTheme.formatNailsPerSecond(1_150) == ShortNumberFormatter.string(1_150))
    }

    @Test func spokenSwitchesToWords() {
        #expect(ShortNumberFormatter.spoken(12_500) == "12,500")
        #expect(ShortNumberFormatter.spoken(45_600_000) == "45.6 million")
    }
}
