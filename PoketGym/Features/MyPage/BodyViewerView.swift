import SceneKit
import SwiftUI

/// One pose of the muscleman: always a picture, and a 3D model when one exists for it.
struct BodyPose: Identifiable, Hashable {
    let id: String
    let name: String
    /// File name (without extension) of the bundled USDZ model, if the pose has one.
    var model: String? = nil

    var imageName: String { "Brand/mm_\(id)" }

    static let all: [BodyPose] = [
        .init(id: "apose", name: "차렷", model: "muscleman_apose"),
        .init(id: "sidechest", name: "사이드 체스트"),
        .init(id: "lats", name: "백 랫 스프레드"),
        .init(id: "crab", name: "모스트 머스큘러"),
        .init(id: "overhead", name: "오버헤드 프레스"),
        .init(id: "squat", name: "스쿼트"),
        .init(id: "victory", name: "승리 포즈"),
    ]
}

/// SceneKit view of a bundled model. One finger turns it all the way around, two fingers zoom;
/// it turns slowly by itself until touched.
struct ModelSceneView: UIViewRepresentable {
    let modelName: String

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.allowsCameraControl = true
        view.autoenablesDefaultLighting = false
        view.scene = Self.scene(named: modelName)
        view.pointOfView = view.scene?.rootNode.childNode(withName: "camera", recursively: false)
        view.defaultCameraController.interactionMode = .orbitTurntable
        view.defaultCameraController.inertiaEnabled = true
        view.defaultCameraController.target = SCNVector3(0, 0.5, 0)
        context.coordinator.startSpin(view)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        if context.coordinator.current != modelName {
            context.coordinator.current = modelName
            view.scene = Self.scene(named: modelName)
            view.pointOfView = view.scene?.rootNode.childNode(withName: "camera", recursively: false)
            context.coordinator.startSpin(view)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(current: modelName) }

    final class Coordinator {
        var current: String
        init(current: String) { self.current = current }

        func startSpin(_ view: SCNView) {
            guard !UIAccessibility.isReduceMotionEnabled, let body = view.scene?.rootNode.childNode(withName: "body", recursively: false) else { return }
            body.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 14)), forKey: "spin")
        }
    }


    /// Reads the bundled `.pgmesh` file: "PGM1", vertex and face counts, then float32 positions,
    /// normals and texture coordinates, then uint32 triangle indices.
    static func loadGeometry(named name: String) -> SCNGeometry? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "pgmesh"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe), data.count > 12,
              data.prefix(4) == Data("PGM1".utf8) else { return nil }
        let v = Int(data.subdata(in: 4..<8).withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) })
        let f = Int(data.subdata(in: 8..<12).withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) })
        let posEnd = 12 + v * 12, nrmEnd = posEnd + v * 12, uvEnd = nrmEnd + v * 8, idxEnd = uvEnd + f * 12
        guard data.count >= idxEnd else { return nil }
        let positions = SCNGeometrySource(data: data.subdata(in: 12..<posEnd), semantic: .vertex, vectorCount: v,
                                          usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
        let normals = SCNGeometrySource(data: data.subdata(in: posEnd..<nrmEnd), semantic: .normal, vectorCount: v,
                                        usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
        let uvs = SCNGeometrySource(data: data.subdata(in: nrmEnd..<uvEnd), semantic: .texcoord, vectorCount: v,
                                    usesFloatComponents: true, componentsPerVector: 2, bytesPerComponent: 4, dataOffset: 0, dataStride: 8)
        let element = SCNGeometryElement(data: data.subdata(in: uvEnd..<idxEnd), primitiveType: .triangles, primitiveCount: f,
                                         bytesPerIndex: 4)
        let geometry = SCNGeometry(sources: [positions, normals, uvs], elements: [element])
        let material = SCNMaterial()
        material.lightingModel = .blinn
        if let path = Bundle.main.path(forResource: name + "_tex", ofType: "jpg") { material.diffuse.contents = UIImage(contentsOfFile: path) }
        else { material.diffuse.contents = UIColor(white: 0.62, alpha: 1) }
        material.specular.contents = UIColor(white: 0.25, alpha: 1)
        material.shininess = 0.35
        geometry.materials = [material]
        return geometry
    }

    /// Eye patches (x, y, z triples: centre, inner ring, outer ring) sampled from the face surface of muscleman_apose.
    private static let eyePoints: [[Float]] = [
        [0.07757, 0.946, -0.0135, 0.07807, 0.946, -0.0116, 0.07809, 0.9468, -0.01166, 0.07809, 0.94755, -0.01185, 0.07812, 0.94819, -0.01216, 0.07813, 0.94868, -0.01255, 0.0781, 0.94899, -0.01301, 0.07804, 0.9491, -0.0135, 0.07796, 0.94899, -0.01399, 0.07777, 0.94868, -0.01445, 0.07752, 0.94819, -0.01484, 0.07726, 0.94755, -0.01515, 0.07705, 0.9468, -0.01534, 0.07685, 0.946, -0.0154, 0.07674, 0.9452, -0.01534, 0.07669, 0.94445, -0.01515, 0.07672, 0.94381, -0.01484, 0.07683, 0.94332, -0.01445, 0.07699, 0.94301, -0.01399, 0.07719, 0.9429, -0.0135, 0.07737, 0.94301, -0.01301, 0.07755, 0.94332, -0.01255, 0.07774, 0.94381, -0.01216, 0.0779, 0.94445, -0.01185, 0.07801, 0.9452, -0.01166, 0.07829, 0.946, -0.0097, 0.0783, 0.9476, -0.00983, 0.07831, 0.9491, -0.01021, 0.07824, 0.95038, -0.01081, 0.07813, 0.95137, -0.0116, 0.07807, 0.95199, -0.01252, 0.078, 0.9522, -0.0135, 0.07797, 0.95199, -0.01448, 0.07792, 0.95137, -0.0154, 0.07735, 0.95038, -0.01619, 0.07667, 0.9491, -0.01679, 0.0761, 0.9476, -0.01717, 0.07564, 0.946, -0.0173, 0.07541, 0.9444, -0.01717, 0.07539, 0.9429, -0.01679, 0.07559, 0.94162, -0.01619, 0.07588, 0.94063, -0.0154, 0.07631, 0.94001, -0.01448, 0.0768, 0.9398, -0.0135, 0.07716, 0.94001, -0.01252, 0.07753, 0.94063, -0.0116, 0.07784, 0.94162, -0.01081, 0.07809, 0.9429, -0.01021, 0.07822, 0.9444, -0.00983],
        [0.07764, 0.946, 0.0135, 0.07715, 0.946, 0.0154, 0.0777, 0.9468, 0.01534, 0.07801, 0.94755, 0.01515, 0.07821, 0.94819, 0.01484, 0.07834, 0.94868, 0.01445, 0.07844, 0.94899, 0.01399, 0.07851, 0.9491, 0.0135, 0.07856, 0.94899, 0.01301, 0.07858, 0.94868, 0.01255, 0.07856, 0.94819, 0.01216, 0.07841, 0.94755, 0.01185, 0.0782, 0.9468, 0.01166, 0.07799, 0.946, 0.0116, 0.07776, 0.9452, 0.01166, 0.07752, 0.94445, 0.01185, 0.07732, 0.94381, 0.01216, 0.07712, 0.94332, 0.01255, 0.07687, 0.94301, 0.01301, 0.07662, 0.9429, 0.0135, 0.07644, 0.94301, 0.01399, 0.07638, 0.94332, 0.01445, 0.07635, 0.94381, 0.01484, 0.07639, 0.94445, 0.01515, 0.07668, 0.9452, 0.01534, 0.07626, 0.946, 0.0173, 0.07756, 0.9476, 0.01717, 0.07792, 0.9491, 0.01679, 0.07821, 0.95038, 0.01619, 0.07851, 0.95137, 0.0154, 0.07873, 0.95199, 0.01448, 0.07895, 0.9522, 0.0135, 0.07904, 0.95199, 0.01252, 0.07894, 0.95137, 0.0116, 0.07883, 0.95038, 0.01081, 0.07863, 0.9491, 0.01021, 0.07847, 0.9476, 0.00983, 0.07821, 0.946, 0.0097, 0.07797, 0.9444, 0.00983, 0.07776, 0.9429, 0.01021, 0.07744, 0.94162, 0.01081, 0.07707, 0.94063, 0.0116, 0.07669, 0.94001, 0.01252, 0.07621, 0.9398, 0.0135, 0.07578, 0.94001, 0.01448, 0.07544, 0.94063, 0.0154, 0.07519, 0.94162, 0.01619, 0.07502, 0.9429, 0.01679, 0.07525, 0.9444, 0.01717],
    ]
    private static let eyeIndices: [Int32] = [0, 1, 2, 1, 25, 26, 1, 26, 2, 0, 2, 3, 2, 26, 27, 2, 27, 3, 0, 3, 4, 3, 27, 28, 3, 28, 4, 0, 4, 5, 4, 28, 29, 4, 29, 5, 0, 5, 6, 5, 29, 30, 5, 30, 6, 0, 6, 7, 6, 30, 31, 6, 31, 7, 0, 7, 8, 7, 31, 32, 7, 32, 8, 0, 8, 9, 8, 32, 33, 8, 33, 9, 0, 9, 10, 9, 33, 34, 9, 34, 10, 0, 10, 11, 10, 34, 35, 10, 35, 11, 0, 11, 12, 11, 35, 36, 11, 36, 12, 0, 12, 13, 12, 36, 37, 12, 37, 13, 0, 13, 14, 13, 37, 38, 13, 38, 14, 0, 14, 15, 14, 38, 39, 14, 39, 15, 0, 15, 16, 15, 39, 40, 15, 40, 16, 0, 16, 17, 16, 40, 41, 16, 41, 17, 0, 17, 18, 17, 41, 42, 17, 42, 18, 0, 18, 19, 18, 42, 43, 18, 43, 19, 0, 19, 20, 19, 43, 44, 19, 44, 20, 0, 20, 21, 20, 44, 45, 20, 45, 21, 0, 21, 22, 21, 45, 46, 21, 46, 22, 0, 22, 23, 22, 46, 47, 22, 47, 23, 0, 23, 24, 23, 47, 48, 23, 48, 24, 0, 24, 1, 24, 48, 25, 24, 25, 1]

    private static func eyeGeometry(_ points: [Float]) -> SCNGeometry {
        let source = SCNGeometrySource(vertices: stride(from: 0, to: points.count, by: 3).map { SCNVector3(points[$0], points[$0 + 1], points[$0 + 2]) })
        let geometry = SCNGeometry(sources: [source], elements: [SCNGeometryElement(indices: eyeIndices, primitiveType: .triangles)])
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = UIColor.white
        material.isDoubleSided = true
        geometry.materials = [material]
        return geometry
    }

    /// The model, centered, with a soft three-light rig and a camera framed on the whole body.
    static func scene(named name: String) -> SCNScene {
        let scene = SCNScene()
        let holder = SCNNode()
        holder.name = "body"
        if let geometry = loadGeometry(named: name) {
            let node = SCNNode(geometry: geometry)
            // The mesh faces sideways in its file; turn it so the pose starts facing the camera.
            node.eulerAngles.y = -.pi / 2
            // Two white eyes laid flat on the face (mesh space), following its surface.
            for points in Self.eyePoints {
                node.addChildNode(SCNNode(geometry: Self.eyeGeometry(points)))
            }
            holder.addChildNode(node)
        }
        scene.rootNode.addChildNode(holder)

        let camera = SCNNode()
        camera.name = "camera"
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 34
        camera.camera?.zNear = 0.05
        camera.position = SCNVector3(0, 0.52, 2.5)
        scene.rootNode.addChildNode(camera)

        func light(_ type: SCNLight.LightType, _ intensity: CGFloat, _ position: SCNVector3) -> SCNNode {
            let node = SCNNode()
            node.light = SCNLight()
            node.light?.type = type
            node.light?.intensity = intensity
            node.position = position
            node.look(at: SCNVector3(0, 0.5, 0))
            return node
        }
        scene.rootNode.addChildNode(light(.ambient, 450, SCNVector3(0, 1, 2)))
        scene.rootNode.addChildNode(light(.directional, 900, SCNVector3(1.5, 2, 2.5)))
        scene.rootNode.addChildNode(light(.directional, 500, SCNVector3(-2, 1, -1.5)))
        return scene
    }
}

/// The muscleman from every side: pick a pose; poses with a 3D model can be turned and zoomed.
struct BodyViewerView: View {
    @Environment(\.theme) private var theme
    @State private var pose = BodyPose.all[0]

    var body: some View {
        PGScreen {
            Text("내 근육맨").font(PGFont.question).padding(.top, 4)
            stage
            Text(pose.model != nil ? "손가락으로 돌려 보고, 두 손가락으로 크게 볼 수 있어요" : "이 포즈의 3D 모델은 아직 없어요")
                .font(PGFont.caption).muted()
                .frame(maxWidth: .infinity, alignment: .center)
            posePicker
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }

    private var stage: some View {
        ZStack {
            if let model = pose.model {
                ModelSceneView(modelName: model)
                    .accessibilityLabel("\(pose.name) 3D 모델. 한 손가락으로 돌려 볼 수 있어요")
                    .accessibilityIdentifier("body.model3d")
            } else {
                Image(pose.imageName).resizable().scaledToFit().padding(8)
                    .accessibilityLabel("\(pose.name) 포즈")
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 420)
        .background(Color(red: 0.07, green: 0.07, blue: 0.08), in: RoundedRectangle(cornerRadius: PGMetric.cardRadius, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if pose.model != nil {
                Label("3D", systemImage: "rotate.3d").font(.pg(size: 12, weight: .bold)).foregroundStyle(.white.opacity(0.8)).padding(12)
            }
        }
    }

    private var posePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(BodyPose.all) { item in
                    Button { withAnimation(.snappy) { pose = item } } label: {
                        VStack(spacing: 6) {
                            Image(item.imageName).resizable().scaledToFill()
                                .frame(width: 66, height: 88, alignment: .top).clipped()
                                .background(Color.black)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(theme.text.opacity(item == pose ? 0.9 : 0.15), lineWidth: item == pose ? 2 : 1))
                            Text(item.name).font(.pg(size: 11, weight: .bold)).lineLimit(1).frame(width: 78)
                            if item.model != nil { Text("3D").font(.pg(size: 10, weight: .bold)).muted() }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.model != nil ? "\(item.name), 3D" : item.name)
                    .accessibilityAddTraits(item == pose ? .isSelected : [])
                }
            }
        }
    }
}
