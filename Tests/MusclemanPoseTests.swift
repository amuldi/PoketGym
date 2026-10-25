import UIKit
import XCTest
@testable import PoketGym

final class MusclemanPoseTests: XCTestCase {
    func testEveryMusclemanPoseImageIsBundled() {
        for pose in ["apose", "crab", "lats", "overhead", "sidechest", "squat", "victory"] {
            XCTAssertNotNil(UIImage(named: "Brand/mm_\(pose)"), pose)
        }
    }

    func testMuscleMapHasABodyAndMaskForEveryMuscle() {
        for side in MuscleFigure.Side.allCases {
            XCTAssertNotNil(UIImage(named: "Body/body_\(side.rawValue)"), side.rawValue)
            let muscles = side == .front ? MuscleFigure.frontMuscles : MuscleFigure.backMuscles
            for muscle in muscles { XCTAssertNotNil(UIImage(named: "Body/mask_\(side.rawValue)_\(muscle.rawValue)"), "\(side) \(muscle)") }
        }
    }
}
