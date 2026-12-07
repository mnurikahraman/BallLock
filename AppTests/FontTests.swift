import SwiftUI
import Testing
import UIKit
@testable import BallLock

@MainActor
@Suite("Bundled fonts")
struct FontTests {
    @Test(arguments: [Font.Weight.medium, .semibold, .bold])
    func oswaldWeightsAreRegistered(weight: Font.Weight) {
        #expect(UIFont(name: Font.oswald(weight), size: 17) != nil)
    }
}
