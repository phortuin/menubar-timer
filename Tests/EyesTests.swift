import Foundation
import Testing

struct EyesTests {
    @Test func halfABlinkCoversMostOfTheWay() {
        let lid = approach(0, to: 1, after: 0.25)
        #expect(lid > 0.9)
        #expect(lid < 1)
    }

    @Test func aMoveIsTheSameAtAnyFrameRate() {
        var at60 = 0.0
        for _ in 0..<15 {
            at60 = approach(at60, to: 1, after: 1.0 / 60)
        }
        var at120 = 0.0
        for _ in 0..<30 {
            at120 = approach(at120, to: 1, after: 1.0 / 120)
        }
        #expect(abs(at60 - at120) < 1e-9)
        #expect(abs(at60 - approach(0, to: 1, after: 0.25)) < 1e-9)
    }

    let eyes = CGPoint(x: 1000, y: 1100)

    @Test func aPointerJustBelowLooksAllTheWayDown() {
        let pose = following(pointer: CGPoint(x: 1000, y: 1080), eyes: eyes)
        #expect(pose.x == 0.5)
        #expect(pose.y == 1)
    }

    @Test func aPointerToTheLeftSendsTheEyesToTheLeftEnd() {
        let pose = following(pointer: CGPoint(x: 900, y: 1100), eyes: eyes)
        #expect(pose.x == 0)
        #expect(pose.y == 0)
    }

    @Test func aPointerDownAndLeftLooksDownAndLeft() {
        // 300 left and 400 down: three fifths to the left, four fifths down.
        let pose = following(pointer: CGPoint(x: 700, y: 700), eyes: eyes)
        #expect(abs(pose.x - 0.2) < 1e-9)
        #expect(abs(pose.y - 0.8) < 1e-9)
    }

    @Test func aPointerAboveTheEyesKeepsThemLevel() {
        #expect(following(pointer: CGPoint(x: 1000, y: 1150), eyes: eyes).y == 0)
    }

    @Test func aPointerOnTheEyesLeavesThemInTheMiddle() {
        #expect(following(pointer: eyes, eyes: eyes) == EyePose())
    }
}
