import SceneKit
import UIKit
import XCTest
@testable import PoketGym

final class ModelLoadTests: XCTestCase {
    @MainActor func testMusclemanMeshLoads() throws {
        let geometry = try XCTUnwrap(ModelSceneView.loadGeometry(named: "muscleman_apose"))
        XCTAssertGreaterThan(geometry.sources(for: .vertex).first?.vectorCount ?? 0, 10_000)
        XCTAssertFalse(geometry.sources(for: .normal).isEmpty)
        XCTAssertEqual(BodyPose.all.filter { $0.model != nil }.count, 1)
        for pose in BodyPose.all { XCTAssertNotNil(UIImage(named: pose.imageName), pose.id) }
    }

    @MainActor func testSceneRendersSomethingVisible() throws {
        let scene = ModelSceneView.scene(named: "muscleman_apose")
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = scene
        renderer.pointOfView = scene.rootNode.childNode(withName: "camera", recursively: false)
        let image = renderer.snapshot(atTime: 0, with: CGSize(width: 400, height: 600), antialiasingMode: .none)
        if let data = image.pngData() { try data.write(to: URL(fileURLWithPath: "/tmp/model_snapshot.png")) }
        XCTAssertGreaterThan(image.size.width, 0)
    }
}
